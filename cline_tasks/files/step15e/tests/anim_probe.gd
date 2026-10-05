extends SceneTree

# Task 15e probe: tier-2 animations, run, dodge roll, hurt / die, thrust / aim /
# cast. 15_character_creation.md §7.1, §7.3, §6.3.
# Run: godot --headless --path . -s res://tests/anim_probe.gd

const TEST_SEED := 20260227
const DT := 1.0 / 60.0

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	root.get_node("GameSession").set("world_draft", {"name": "T", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


# Inside a physics frame, so move_and_slide() uses the physics step.
func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_run()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _solid(world: WorldData, x: int, z: int) -> bool:
	return Constants.is_solid(world.get_tile(x, 0, z))


func _place(player: Node2D, x: float, ground: int) -> void:
	player.call("set_tile_pos", Vector2(x, float(ground)))
	player.set("velocity", Vector2.ZERO)
	player.set("dodging", false)
	player.set_meta("dodge_cd", 0.0)
	PlayerMotion.set_crawl(player, false)
	for i: int in 3:
		player.call("_physics_process", DT)


func _run() -> void:
	_main.set_process(false)
	var world: WorldData = _main.get("world")
	var player: Node2D = _main.get("player")
	player.set_physics_process(false)
	var body: Node = player.get("body")
	print("-- dodge roll")
	var ib: Node = root.get_node("InputBindings")
	_check(int((ib.get("DEFAULT_BINDINGS") as Dictionary).get("dodge", 0)) == KEY_CTRL and InputMap.has_action("dodge"),
		"'dodge' action, default Ctrl, rebindable (keybind menu lists it)")
	# flat test strip
	var spawn: Vector3i = world.find_spawn()
	var x0: int = spawn.x + 90
	var base: int = world.get_top_solid_z(x0, 0) + 2
	for x: int in range(x0 - 4, x0 + 40):
		if not _solid(world, x, base):
			world.place(x, 0, base, Constants.T_STONE)
		for z: int in range(base + 1, base + 7):
			if _solid(world, x, z):
				world.dig(x, 0, z)
	_place(player, float(x0) + 0.5, base)
	var sx: float = player.position.x
	_check(PlayerMotion.start_dodge(player, 1.0), "a roll starts on open ground")
	_check(is_equal_approx(float(player.get("body_h")), 28.0), "rolling uses the crawl-height hitbox (14 x 28)")
	var t: float = 0.0
	var iframe_ok: bool = true
	var ended_at: float = -1.0
	for i: int in 40:
		player.call("_physics_process", DT)
		t += DT
		var inv: bool = PlayerMotion.is_invulnerable(player)
		if t < 0.26 - 0.02 and not inv:
			iframe_ok = false
		if t > 0.26 + 0.02 and inv:
			iframe_ok = false
		if ended_at < 0.0 and not bool(player.get("dodging")):
			ended_at = t
	var dist: float = player.position.x - sx
	_check(absf(dist - 96.0) <= 2.0, "a roll covers 96 +-2 px (%.1f)" % dist)
	_check(ended_at > 0.30 and ended_at < 0.36, "a roll lasts 0.32 s (%.3f)" % ended_at)
	_check(iframe_ok, "i-frames for the first 0.26 s, none after")
	_check(not bool(player.get("crawling")) and is_equal_approx(float(player.get("body_h")), 44.0), "stands up after the roll on open ground")
	_place(player, float(x0) + 0.5, base)
	player.set_meta("dodge_cd", 0.0)
	PlayerMotion.start_dodge(player, 1.0)
	for i: int in 22:
		player.call("_physics_process", DT)
	_check(not PlayerMotion.start_dodge(player, 1.0), "cooldown: no second roll right after the first")
	for i: int in 30:
		player.call("_physics_process", DT)
	_check(PlayerMotion.start_dodge(player, -1.0), "cooldown 0.8 s from the start, then a roll is allowed again")
	for i: int in 30:
		player.call("_physics_process", DT)
	PlayerMotion.set_crawl(player, true)
	player.set_meta("dodge_cd", 0.0)
	_check(not PlayerMotion.start_dodge(player, 1.0), "no roll while crawling")
	PlayerMotion.set_crawl(player, false)
	player.set("_on_floor", false)
	_check(not PlayerMotion.start_dodge(player, 1.0), "no roll while airborne")
	# a 2-tile gap: roll under it, then crawl
	_place(player, float(x0) + 0.5, base)
	for x: int in range(x0 + 4, x0 + 12):
		world.place(x, 0, base + 3, Constants.T_STONE)
	player.position.x = float(x0 + 3) * 16.0 + 2.0
	player.set_meta("dodge_cd", 0.0)
	PlayerMotion.start_dodge(player, 1.0)
	for i: int in 30:
		player.call("_physics_process", DT)
	_check(bool(player.get("crawling")) and not PlayerMotion.inside_solid(player), "rolls under a 2-tile gap and comes up crawling")
	for x: int in range(x0 + 4, x0 + 12):
		world.dig(x, 0, base + 3)
	# double tap
	_place(player, float(x0) + 0.5, base)
	player.set_meta("dodge_cd", 0.0)
	Input.action_press("move_right")
	player.call("_physics_process", DT)
	Input.action_release("move_right")
	player.set_meta("tap_clock", float(player.get_meta("tap_clock", 0.0)) + 0.1)
	player.call("_physics_process", DT)
	_check(not bool(player.get("dodging")), "a single tap does not roll")
	# the second press must be a new 'just pressed': probe it through the motion helper
	player.set_meta("tap_move_right", float(player.get_meta("tap_clock", 0.0)) - 0.1)
	var last: float = float(player.get_meta("tap_move_right"))
	var now: float = float(player.get_meta("tap_clock"))
	_check(now - last <= PlayerMotion.DOUBLE_TAP and PlayerMotion.DOUBLE_TAP == 0.25, "double tap window 0.25 s")
	# fuzz: 1,000 rolls from random standing spots never end inside tiles
	print("-- fuzz")
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var inside: int = 0
	var tried: int = 0
	var x: int = spawn.x - 500
	while tried < 1000 and x < spawn.x + 2000:
		x += 1 + rng.randi() % 3
		var surf: int = world.get_surface_z(x, 0)
		var zs: Array = []
		for z: int in range(surf - 60, surf + 2):
			if _solid(world, x, z) and not _solid(world, x, z + 1) and not _solid(world, x, z + 2) and not _solid(world, x, z + 3):
				zs.append(z)
		if zs.is_empty():
			continue
		var g: int = zs[rng.randi() % zs.size()]
		_place(player, float(x) + 0.5, g)
		if not bool(player.get("_on_floor")):
			continue
		tried += 1
		player.set_meta("dodge_cd", 0.0)
		if not PlayerMotion.start_dodge(player, -1.0 if rng.randf() < 0.5 else 1.0):
			continue
		var bad: bool = false
		for i: int in 26:
			player.call("_physics_process", DT)
		if PlayerMotion.inside_solid(player):
			bad = true
		if bad:
			inside += 1
	_check(tried == 1000, "fuzz: 1,000 rolls from standing spots in the seeded world (%d)" % tried)
	_check(inside == 0, "fuzz: no roll ends inside a tile (%d bad)" % inside)
	# ---- animation states
	print("-- animation states")
	_place(player, float(x0) + 0.5, base)
	var an := PlayerAnimation.new()
	player.set("velocity", Vector2(262.0, 0.0))
	player.set("_on_floor", true)
	an.step(player, DT)
	_check(an.lower == "run" and an.upper == "run", "sprint plays run (doc §7.3)")
	player.set("velocity", Vector2.ZERO)
	player.set("dodging", true)
	player.set("dodge_time", 0.17)
	an.step(player, DT)
	_check(an.lower == "dodge" and an.lower_frame == 3, "dodging: dodge frame by roll time (0.17 s -> frame 4 of 6)")
	player.set("dodging", false)
	player.set("hurt_time", 0.05)
	an.step(player, DT)
	_check(an.upper == "hurt" and an.lower == "hurt" and an.upper_frame == 0, "hurt: 0.2 s, frame 1 then 2")
	player.set("hurt_time", 0.15)
	an.step(player, DT)
	_check(an.upper == "hurt" and an.upper_frame == 1, "hurt frame 2 in the second half")
	player.set("hurt_time", 0.3)
	an.step(player, DT)
	_check(an.upper != "hurt", "hurt ends after 0.2 s")
	player.set("hurt_time", -1.0)
	player.set("dead", true)
	for i: int in 60:
		an.step(player, DT)
	_check(an.lower == "die" and an.lower_frame == 5, "die plays once and holds the last frame")
	player.set("dead", false)
	an.step(player, DT)
	# fall > 3 tiles -> land
	player.set("_on_floor", false)
	player.set("velocity", Vector2(0, 300))
	an.step(player, DT)
	player.position.y += 64.0
	an.step(player, DT)
	player.set("_on_floor", true)
	player.set("velocity", Vector2.ZERO)
	an.step(player, DT)
	_check(an.lower == "land", "a fall of more than 3 tiles lands with 'land' (0.1 s)")
	for i: int in 8:
		an.step(player, DT)
	_check(an.lower == "idle", "land returns to idle")
	# thrust / aim / cast from the held weapon
	player.set("_swinging", true)
	for kind: Array in [["thrust", 0.5, 1], ["cast", 0.5, 1], ["cast", 0.9, 2]]:
		player.set("action", kind[0])
		player.set("action_progress", kind[1])
		an.step(player, DT)
		_check(an.upper == kind[0] and an.upper_frame == kind[2], "%s at progress %.1f -> frame %d" % kind)
	player.set("action", "aim")
	var aims: Array = []
	for a: float in [deg_to_rad(50.0), 0.0, deg_to_rad(-50.0)]:
		player.set("aim_angle", a)
		an.step(player, DT)
		aims.append(an.upper_frame)
	_check(aims == [0, 1, 2], "aim: up > 30 deg, forward, down < -30 deg")
	player.set("action", "")
	player.set("_swinging", false)
	# every weapon rig.kind maps to an action (doc §6.3)
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons_catalog.json"))
	var map: Dictionary = CharacterRig.rig_data()["action_from_rig_kind"]
	var kinds: Dictionary = {}
	var unmapped: Array = []
	for w: Variant in cat.get("items", []):
		var rk: Variant = (w as Dictionary).get("rig", null)
		if rk is Dictionary:
			var k: String = str((rk as Dictionary).get("kind", ""))
			kinds[k] = true
			if not map.has(k):
				unmapped.append(k)
	_check(unmapped.is_empty() and kinds.size() >= 10, "every weapon rig.kind (%d kinds) maps to swing/thrust/aim/cast %s" % [kinds.size(), str(unmapped)])
	var acts_ok: bool = true
	for k: Variant in kinds:
		var a2: String = str(map[k])
		if not (a2 in ["swing", "thrust", "aim", "cast"]):
			acts_ok = false
	_check(acts_ok, "actions are only swing / thrust / aim / cast")
	var sample_ok: bool = true
	for w: Variant in cat.get("items", []):
		var wd: Dictionary = w
		var rk2: Variant = wd.get("rig", null)
		if rk2 is Dictionary and ItemRegistry.get_item(str(wd["id"])) != null:
			if PlayerBody.action_for_item(str(wd["id"])) != str(map[str((rk2 as Dictionary)["kind"])]):
				sample_ok = false
	_check(sample_ok, "PlayerBody.action_for_item() follows the catalog for every weapon")
	# fallbacks: every anim resolves for every tier set (doc §7.1)
	var fb_ok: bool = true
	for tiers: Array in [[1], [1, 2], [1, 2, 3]]:
		CharacterRig.available_tiers = tiers
		for a3: Variant in CharacterRig.anim_names():
			var r: String = CharacterRig.resolve_anim(str(a3))
			var rl: String = CharacterRig.resolve_anim(str(a3), true)
			if not tiers.has(int(CharacterRig.anim_info(r)["tier"])) or not CharacterRig.anim_info(rl).has("start_lower"):
				fb_ok = false
	CharacterRig.available_tiers = [1, 2, 3]
	_check(fb_ok, "every fallback resolves (tier 1 only, 1+2, all)")
	_check(CharacterRig.resolve_anim("dodge", true) == "dodge" and CharacterRig.resolve_anim("thrust") == "thrust", "with all tiers, tier-2 anims play themselves")
	# the rig shows it
	var rig: CharacterRig = body.get("rig")
	rig.set_frames("dodge", 3, "dodge", 3)
	_check(rig.lower_anim == "dodge" and is_equal_approx(rig.layer_sprite("Head").rotation, PI * 1.5), "the rig turns the head with the roll (dodge frame 4: 270 degrees)")
	# hurt / die hooks
	body.call("on_damaged")
	_check(is_equal_approx(float(player.get("hurt_time")), 0.0), "on_damaged() starts the hurt anim (wired to 11A Health.damaged if present)")
	body.call("on_died")
	_check(bool(player.get("dead")), "on_died() plays die (wired to 11A Health.died if present)")
	body.call("on_revived")
	player.set("hurt_time", -1.0)
