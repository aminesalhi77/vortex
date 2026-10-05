extends SceneTree
## Task 11A probe: health, player life + mana, death/respawn, HUD.
## Run: GODOT --headless --path . -s res://tests/combat_probe_a.gd
## Test scripts can't see autoloads at compile time, so nothing here is typed
## as PlayerCombat / Health / DamageInfo: everything goes through load()/get()/call().

var _pass: int = 0
var _fail: int = 0
var main: Node
var combat: Node
var player: Node2D
var pc: Node2D
var di: GDScript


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


func _hit(target: Node, amount: int, team: int) -> void:
	combat.call("hit", target, di.call("make", amount, team))


func _run() -> void:
	print("== combat_probe_a (11A) ==")
	di = load("res://scripts/combat/damage_info.gd")
	_unit_health()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(90)
	combat = root.get_node_or_null("Combat")
	_check("Combat autoload exists", combat != null)
	if combat == null:
		_end()
		return
	_check("Combat.world is set by main.gd", combat.get("world") != null)
	player = main.get("player")
	pc = player.get_node_or_null("PlayerCombat") if player != null else null
	_check("PlayerCombat is a child of the player", pc != null)
	if pc == null:
		_end()
		return
	_check("Combat.player_combat points at it", combat.get("player_combat") == pc)
	var r: Rect2 = pc.call("hurt_rect")
	# Hitbox is 14×44 as of task 15c (was 14×26). Crawling shrinks it to 14×28,
	# which is covered by player_rig_probe; this check runs standing.
	var want := Rect2(player.global_position - Vector2(7.0, 44.0), Vector2(14.0, 44.0))
	_check("hurt_rect = the player's 14x44 collision box at the feet", r.is_equal_approx(want), "%s vs %s" % [r, want])
	_check("player is not inside a tile (Combat agrees with the player's collision)", not bool(combat.call("box_hits", r.grow(-0.1))))
	_check("player stands on ground Combat sees as solid", bool(combat.call("box_hits", Rect2(r.position + Vector2(0.0, 2.0), r.size))))
	if player.has_method("_is_solid"):
		var mismatches: int = 0
		var base := Vector2i(floori(player.global_position.x / 16.0), floori(player.global_position.y / 16.0))
		for dx in range(-20, 21):
			for dy in range(-15, 16):
				var tx: int = base.x + dx
				var ty: int = base.y + dy
				if bool(combat.call("is_solid_tile", tx, ty)) != bool(player.call("_is_solid", tx, -ty)):
					mismatches += 1
		_check("Combat.is_solid_tile matches VortexPlayer._is_solid on 1271 cells", mismatches == 0, str(mismatches))
	var hud: Node = main.find_child("CombatHUD", true, false)
	_check("CombatHUD is in the HUD layer", hud != null and hud.get_parent() is CanvasLayer)

	var ph: Node = pc.get("health")
	var hp0: int = int(ph.get("hp"))
	_check("player starts with 100 life", hp0 == 100)
	_hit(pc, 10, 1)
	_check("an enemy hit hurts the player", int(ph.get("hp")) == hp0 - 10)
	_hit(pc, 10, 1)
	_check("i-frames: a second hit right after does nothing", int(ph.get("hp")) == hp0 - 10)
	ph.set("_invuln_left", 0.0)
	_hit(pc, 10, 0)
	_check("the player's own team can't hurt it", int(ph.get("hp")) == hp0 - 10)
	_check("mana: spend 30 of 100", bool(pc.call("spend_mana", 30)) and absf(float(pc.get("mana")) - 70.0) < 0.5)
	pc.set("mana", 5.0)
	_check("mana: not enough -> refused, nothing spent", not bool(pc.call("spend_mana", 30)) and float(pc.get("mana")) >= 5.0 and float(pc.get("mana_denied")) > 0.0)
	await _wait(80)
	_check("mana regenerates", float(pc.get("mana")) > 5.5)
	pc.set("hp_regen", 60.0)
	pc.set("_regen_delay", 0.0)
	await _wait(30)
	_check("life regenerates after the no-damage delay", int(ph.get("hp")) > hp0 - 10)
	pc.set("hp_regen", 1.0)

	var spawn: Vector2 = pc.get("respawn_point")
	_check("respawn_point is set", spawn != Vector2.ZERO)
	pc.set("respawn_time", 0.5)
	ph.set("_invuln_left", 0.0)
	_hit(pc, 9999, 1)
	_check("a lethal hit kills the player (hidden, dead)", bool(pc.get("dead")) and not player.visible)
	await _wait(50)
	_check("the player respawns with full life", not bool(pc.get("dead")) and int(ph.get("hp")) == int(ph.get("max_hp")) and player.visible)
	_check("...at the spawn point", player.global_position.distance_to(spawn) < 20.0, "%s vs %s" % [player.global_position, spawn])
	await _wait(60)
	_check("...and not inside a tile", not bool(combat.call("box_hits", (pc.call("hurt_rect") as Rect2).grow(-0.1))))
	_end()


func _end() -> void:
	print("COMBAT_PROBE_A PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _unit_health() -> void:
	var hs: GDScript = load("res://scripts/combat/health.gd")
	var h: Node = hs.new()
	h.set("max_hp", 50)
	h.set("defense", 10)
	h.set("invuln_time", 0.5)
	h.set("team", 1)
	root.add_child(h)
	var dealt: int = h.call("take_damage", di.call("make", 20, 0))
	_check("defense: 20 dmg vs 10 def = 15", dealt == 15 and int(h.get("hp")) == 35)
	_check("i-frames block the next hit", int(h.call("take_damage", di.call("make", 20, 0))) == 0)
	var ally: Node = hs.new()
	ally.set("team", 1)
	root.add_child(ally)
	_check("same team can't hurt itself", int(ally.call("take_damage", di.call("make", 20, 1))) == 0)
	var got := [false]
	ally.connect("died", func(_i: Variant) -> void: got[0] = true)
	ally.call("take_damage", di.call("make", 999, 0))
	_check("death: hp 0 and died signal", bool(ally.get("dead")) and int(ally.get("hp")) == 0 and got[0])
	var c: RefCounted = di.call("make", 10, 0)
	c.set("crit", true)
	var h3: Node = hs.new()
	root.add_child(h3)
	_check("crit doubles damage", int(h3.call("take_damage", c)) == 20)
	h.queue_free()
	ally.queue_free()
	h3.queue_free()
