extends SceneTree

# Renown x combat (task 16D, needs 11A + 11B): kills earn Renown, rank perks
# raise max life / mana / defense / damage / move speed, perks never stack.
# Run: godot --headless --path . -s res://tests/renown_combat_probe.gd

const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0


func _initialize() -> void:
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_run()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _hit(target: Node2D, amount: int) -> int:
	var combat: Node = root.get_node("Combat")
	var info: Object = (load("res://scripts/combat/damage_info.gd") as GDScript).call("make", amount, 0, Vector2.ZERO, null)
	return int(combat.call("hit", target, info))


func _run() -> void:
	_main.set_process(false)
	var renown: Node = root.get_node_or_null("Renown")
	var spawner: Node = _main.get_node_or_null("EnemySpawner")
	var pc: Node2D = _main.get("player_combat")
	var player: Node2D = _main.get("player")
	_check(renown != null and spawner != null and pc != null, "Renown, EnemySpawner and PlayerCombat are all in the game")
	if renown == null or spawner == null or pc == null:
		return
	var h: Object = pc.get("health")
	_check(int(pc.get("max_hp")) == 100 and int(h.get("max_hp")) == 100 and int(h.get("defense")) == 0, "rank 1: 100 max life, 0 defense")

	var slime: Node2D = spawner.call("spawn_slime", player.global_position + Vector2(48.0, -2.0))
	var slime_hp: int = int(slime.get("max_hp"))
	var combat_before: float = float((renown.get("sources") as Dictionary).get("combat", 0.0))
	var dealt_rank1: int = _hit(slime, 10)
	_check(dealt_rank1 == 10, "rank 1: a 10-damage hit deals 10 (%d)" % dealt_rank1)
	_hit(slime, 9999)
	var gained: float = float((renown.get("sources") as Dictionary).get("combat", 0.0)) - combat_before
	_check(gained >= float(slime_hp) * 0.25 - 0.01, "killing a %d-life slime earns combat Renown (+%.1f)" % [slime_hp, gained])

	for b: String in ["buried_king", "the_choir", "rotmother", "mouths_keeper"]:
		renown.call("boss_defeated", b)
	renown.call("award", "debug", 10000000.0)
	_check(int(renown.get("level")) == 42 and int(renown.call("rank_index")) == 13, "with 4 bosses Renown reaches level 42 (Starbound)")
	_check(int(pc.get("max_hp")) == 130 and int(h.get("max_hp")) == 130, "Starbound perks: 130 max life (%d)" % int(pc.get("max_hp")))
	_check(int(h.get("hp")) == 130, "gaining max life also fills the new hearts (%d)" % int(h.get("hp")))
	_check(int(pc.get("max_mana")) == 130, "Starbound perks: 130 max mana (%d)" % int(pc.get("max_mana")))
	_check(int(h.get("defense")) == 4, "Starbound perks: 4 defense")
	var slime2: Node2D = spawner.call("spawn_slime", player.global_position + Vector2(-48.0, -2.0))
	var dealt: int = _hit(slime2, 100)
	_check(dealt == 106, "Starbound perks: +6%% damage, a 100 hit deals 106 (%d)" % dealt)
	var walk: float = float(player.call("move_speed"))
	_check(absf(walk - 150.0 * 1.05) < 0.01, "Starbound perks: walk speed 157.5 (%.1f)" % walk)
	renown.emit_signal("changed")
	renown.emit_signal("changed")
	_check(int(pc.get("max_hp")) == 130 and int(h.get("defense")) == 4, "re-applying perks never stacks them")
	var hurt: Object = (load("res://scripts/combat/damage_info.gd") as GDScript).call("make", 20, 1, Vector2.ZERO, null)
	var taken: int = int(root.get_node("Combat").call("hit", pc, hurt))
	_check(taken == 18, "enemy hits are not boosted by the damage perk; defense 4 takes 2 off (%d)" % taken)
