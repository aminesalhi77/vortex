extends SceneTree

# Task 15c probe: the HD player in the game. 15_character_creation.md D3, D4,
# §6.1, §7.3. Boots the real game scene (seed 20260227, the seed of doc D4).
# Run: godot --headless --path . -s res://tests/player_rig_probe.gd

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
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	session.set("character", CharacterData.new_character("hollin", "female", "warrior", "Brann"))
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


# Runs inside a physics frame so move_and_slide() uses the physics step when the
# probe drives the player's _physics_process() by hand.
func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_run()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _solid(world: WorldData, x: int, z: int) -> bool:
	return Constants.is_solid(world.get_tile(x, 0, z))


func _tick(player: Node2D, n: int) -> Dictionary:
	var inside: int = 0
	var stood_low: int = 0
	for i: int in n:
		player.call("_physics_process", DT)
		if PlayerMotion.inside_solid(player):
			inside += 1
		if not bool(player.get("crawling")) and PlayerMotion.headroom(player) < 3 and bool(player.get("_on_floor")):
			stood_low += 1
	return {"inside": inside, "stood_low": stood_low}


func _place(player: Node2D, x: int, ground: int) -> void:
	player.call("set_tile_pos", Vector2(float(x) + 0.5, float(ground)))
	player.set("velocity", Vector2.ZERO)
	PlayerMotion.set_crawl(player, false)
	player.call("_physics_process", DT)


# How far each side of the centre the synthetic gap is dug out. The player crawls
# at 75 px/s for 45 ticks (0.75 s = ~56 px = 3.5 tiles), so 8 columns of clear
# corridor on each side comfortably contains the whole walk.
const GAP_HALF := 8


# Builds one synthetic 2-tile gap centred on (gx, gz): solid floor at gz, air at
# gz+1 and gz+2, roof at gz+3 — the strict shape the crawl fuzz needs. `shape`
# varies the ceiling (0 flat, 1 stepped, 2 corner) and `mat` the floor material.
# The centre 5 columns always keep the exact 2-tile section so every sample tests
# the same thing; only the outer columns vary. Returns the tiles it touched so
# _restore_gap() can put the world back exactly.
func _build_gap(world: WorldData, gx: int, gz: int, shape: int, mat: int) -> Array:
	var saved: Array = []
	for dx: int in range(-GAP_HALF - 2, GAP_HALF + 3):
		var x: int = gx + dx
		for dz: int in range(-1, 6):
			var z: int = gz + dz
			saved.append([x, z, world.get_tile(x, 0, z)])
			world.dig(x, 0, z)
	# floor
	for dx: int in range(-GAP_HALF, GAP_HALF + 1):
		world.place(gx + dx, 0, gz, mat)
	# roof at gz+3, varied. |dx| <= 4 is always roofed so the centre is the strict
	# 2-tile section whatever the shape is.
	for dx: int in range(-GAP_HALF, GAP_HALF + 1):
		var h: int = 3
		if shape == 1 and absi(dx) > 4:
			h = 4          # stepped: the roof rises away from the centre
		elif shape == 2 and dx > 4:
			h = -1         # corner: the roof stops, the far side is open
		if h > 0:
			world.place(gx + dx, 0, gz + h, Constants.T_STONE)
	return saved


# Puts back every tile _build_gap() touched. T_AIR is -1, so an air sample is
# restored with dig() and anything else with place().
func _restore_gap(world: WorldData, saved: Array) -> void:
	for e: Variant in saved:
		var a: Array = e
		var x: int = a[0]
		var z: int = a[1]
		var t: int = a[2]
		if t == Constants.T_AIR:
			world.dig(x, 0, z)
		else:
			world.place(x, 0, z, t)


func _run() -> void:
	_main.set_process(false)
	var world: WorldData = _main.get("world")
	var player: Node2D = _main.get("player")
	player.set_physics_process(false)
	var body: Node = player.get("body")
	print("-- player")
	_check(body != null and body is PlayerBody, "the player has a PlayerBody")
	_check(body != null and bool(body.get("active")) and body.get("rig") != null, "character art installed -> the CharacterRig draws the player")
	_check(not (player.get("sprite") as CanvasItem).visible, "the old procedural sprite is hidden (kept as the fallback)")
	var rig: CharacterRig = body.get("rig")
	_check(rig.race_id == "hollin" and str(rig.app.get("gender")) == "female", "main.gd passes GameSession.character to the player")
	_check(is_equal_approx(rig.scale.y, 2.0 / 3.0), "rig scale 2/3: 48x72 art -> 32x48 world px (doc D1)")
	_check(is_equal_approx(float(player.get("body_h")), 44.0) and is_equal_approx(float(player.get("HALF_W")), 7.0), "hitbox 14 x 44 (doc D3)")
	# ---- synthetic corridor: 2 tiles high for 10 columns
	var spawn: Vector3i = world.find_spawn()
	var x0: int = spawn.x + 60
	var base: int = world.get_top_solid_z(x0, 0) + 2
	for x: int in range(x0 - 2, x0 + 34):
		if not _solid(world, x, base):
			world.place(x, 0, base, Constants.T_STONE)
		for z: int in range(base + 1, base + 7):
			if _solid(world, x, z):
				world.dig(x, 0, z)
		if not _solid(world, x, base + 7):
			world.place(x, 0, base + 7, Constants.T_STONE)
	for x: int in range(x0 + 10, x0 + 20):
		world.place(x, 0, base + 3, Constants.T_STONE)
	_check(_solid(world, x0 + 12, base + 3) and not _solid(world, x0 + 12, base + 2), "built a 2-tile-high corridor")
	_place(player, x0 + 2, base)
	_check(not bool(player.get("crawling")) and PlayerMotion.headroom(player) >= 3, "open ground (3+ tiles): standing")
	Input.action_press("move_right")
	var crawled: bool = false
	var inside: int = 0
	var stood_low: int = 0
	var max_x: float = player.position.x
	var crawl_ticks: int = 0
	var crawl_vmax: float = 0.0
	for i: int in 1200:
		var r: Dictionary = _tick(player, 1)
		inside += int(r["inside"])
		stood_low += int(r["stood_low"])
		if bool(player.get("crawling")):
			crawled = true
			crawl_ticks += 1
			if crawl_ticks > 20:
				crawl_vmax = maxf(crawl_vmax, absf(player.velocity.x))
		else:
			crawl_ticks = 0
		max_x = maxf(max_x, player.position.x)
	Input.action_release("move_right")
	_check(crawled, "walking into the 2-tile gap auto-crawls (doc D4)")
	_check(inside == 0, "never inside a solid tile while crawling through")
	_check(stood_low == 0, "never standing under a 2-tile ceiling")
	_check(crawl_vmax > 0.0 and crawl_vmax <= 150.0 * 0.5 + 0.5, "crawl speed = 50%% of walk (%.0f px/s)" % crawl_vmax)
	_check(max_x > float(x0 + 21) * 16.0, "came out of the far end (x %.0f > %d)" % [max_x, (x0 + 21) * 16])
	_tick(player, 5)
	_check(not bool(player.get("crawling")), "stands up again with 3 tiles of headroom")
	# hold down to crawl on open ground
	_place(player, x0 + 4, base)
	_tick(player, 4)
	Input.action_press("move_down")
	_tick(player, 3)
	var down_crawl: bool = bool(player.get("crawling"))
	Input.action_release("move_down")
	_tick(player, 3)
	_check(down_crawl and not bool(player.get("crawling")), "hold S/down to crawl; release to stand")
	# ---- 200 synthetic 2-tile gaps (doc D4)
	#
	# The strict shape this fuzz needs (solid, air, air, roof at z+3) is rare in
	# this project's worldgen: the seeded scan offered only 1, so the three fuzz
	# checks below used to pass on a single sample and a real collision bug could
	# have shipped silently. So the samples are BUILT here, the same way the
	# corridor above builds its own, and the world is restored after each one.
	# Each sample is a real crawl problem; nothing below can pass vacuously.
	var samples: Array = []
	var fx0: int = spawn.x + 60
	var fz0: int = world.get_top_solid_z(fx0, 0) + 2
	var mats: Array[int] = [Constants.T_DIRT, Constants.T_STONE, Constants.T_PLANKS, Constants.T_SAND, Constants.T_WOOD]
	for i: int in 200:
		# Vary the position, the ceiling shape (flat / stepped / corner) and the
		# floor material across the 200 samples.
		var gx: int = fx0 + (i % 20) * 14
		var gz: int = fz0 + int(i / 20) * 8
		samples.append([gx, gz, i % 3, mats[i % mats.size()]])
	_check(samples.size() == 200, "built 200 synthetic 2-tile gaps (%d)" % samples.size())
	var bad_inside: int = 0
	var bad_stuck: int = 0
	var bad_stand: int = 0
	var fuzzed: int = 0
	var restored: int = 0
	var k: int = 0
	for s: Variant in samples:
		var g: Array = s
		var gx: int = g[0]
		var gz: int = g[1]
		var dir: String = "move_right" if k % 2 == 0 else "move_left"
		k += 1
		# Build the gap, run the player through it, then put the world back.
		var saved: Array = _build_gap(world, gx, gz, int(g[2]), int(g[3]))
		fuzzed += 1
		_place(player, gx, gz)
		var sx: float = player.position.x
		Input.action_press(dir)
		var r2: Dictionary = _tick(player, 45)
		if int(r2["inside"]) > 0 or int(r2["stood_low"]) > 0:
			print("     gap ", Vector2i(gx, gz), " ", dir, " ", r2)
		Input.action_release(dir)
		bad_inside += 1 if int(r2["inside"]) > 0 else 0
		bad_stand += 1 if int(r2["stood_low"]) > 0 else 0
		var moved: float = absf(player.position.x - sx)
		var d: float = 16.0 if dir == "move_right" else -16.0
		var open_ahead: bool = PlayerMotion.headroom(player, d) >= 2
		if moved < 4.0 and open_ahead:
			bad_stuck += 1
		_restore_gap(world, saved)
		restored += 1
	_check(fuzzed == 200 and restored == 200, "the fuzz built and ran all 200 gaps (%d built, %d restored)" % [fuzzed, restored])
	_check(bad_inside == 0, "200 gaps: never inside solid (%d bad)" % bad_inside)
	_check(bad_stand == 0, "200 gaps: never standing with < 3 tiles headroom (%d bad)" % bad_stand)
	_check(bad_stuck == 0, "200 gaps: never stuck while the way ahead is open (%d bad)" % bad_stuck)
	# jump is off while crawling (last: a pressed jump stays 'just pressed' for the rest of this frame)
	_place(player, x0 + 14, base)
	_tick(player, 2)
	Input.action_press("jump")
	_tick(player, 6)
	Input.action_release("jump")
	player.set("_jump_buffer", 0.0)
	_check(bool(player.get("crawling")) and player.position.y >= -float(base) * 16.0 - 1.0, "no jumping while crawling")
	_check(is_equal_approx(float(player.get("body_h")), 28.0), "crawl hitbox 14 x 28")
	# ---- held item at the hand anchor, every frame, both facings
	print("-- held item")
	var held: Node2D = player.get("_held_pivot")
	player.call("set_held", "copper_pickaxe", true)
	var off_max: float = 0.0
	for facing: float in [1.0, -1.0]:
		player.set("facing", Vector2(facing, 0.0))
		for i: int in 30:
			player.call("_process", DT)
			body.call("_process", DT)
			var want: Vector2 = body.call("hand_in_player")
			off_max = maxf(off_max, held.position.distance_to(want))
	_check(off_max <= 1.0, "held item pivot sits on the hand anchor (max %.2f px), both facings" % off_max)
	player.call("set_held", "", false)
	# the anchor really is the visible hand: arm_front strip is opaque there, every upper frame
	var hand_ok: bool = true
	var miss: String = ""
	for fit: String in ["male_average", "female_muscular", "male_fat", "female_skinny"]:
		var img: Image = CharacterRig.image_for("body/human_%s_arm_front" % fit)
		for a: Variant in CharacterRig.anim_names():
			for i: int in CharacterRig.frame_count(str(a)):
				var A: Dictionary = CharacterRig.anchors_for(fit, "upper", str(a), i)
				var h: Vector2i = CharacterRig._v(A["hand_front"])
				var n: int = int(CharacterRig.anim_info(str(a))["start_upper"]) + i
				var hit: bool = false
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var px: Vector2i = h + Vector2i(dx, dy)
						if px.x >= 0 and px.y >= 0 and px.x < 48 and px.y < 72 and img.get_pixel(n * 50 + 1 + px.x, 1 + px.y).a8 > 0:
							hit = true
				if not hit:
					hand_ok = false
					miss = "%s %s %d" % [fit, a, i]
	_check(hand_ok, "hand_front anchor is on the drawn hand (+-1 px) on every upper frame %s" % miss)
	# the front arm draws over the held item, the item over the head
	var af: CanvasItem = rig.get_node("ArmFront")
	_check(af.z_index == 1 and held.z_index == 0 and body.get_index() < held.get_index(), "draw order: body < held item < front arm (doc §6.3)")
	# ---- walk frame by distance (1 frame / 15 px)
	print("-- animation drivers")
	_place(player, x0 + 3, base)
	var an := PlayerAnimation.new()
	player.set("velocity", Vector2(150.0, 0.0))
	player.set("_on_floor", true)
	an.step(player, DT)
	var f0: int = an.lower_frame
	var seq: Array = []
	for i: int in 8:
		player.position.x += 15.0
		an.step(player, DT)
		seq.append(an.lower_frame)
	_check(an.lower == "walk" and seq[0] == (f0 + 1) % 8 and seq[7] == (f0 + 8) % 8, "walk: one frame per 15 world px (no foot slide) %s" % str(seq))
	player.set("velocity", Vector2(262.0, 0.0))
	an.step(player, DT)
	_check(an.lower == "run", "sprint speed plays the run cycle")
	player.set("velocity", Vector2.ZERO)
	for i: int in 3:
		an.step(player, 0.25)
	_check(an.lower == "idle" and an.sway in ["swing", "rest"], "standing still -> idle, hair settles")
	player.set("_on_floor", false)
	player.set("velocity", Vector2(0.0, -300.0))
	an.step(player, 0.1)
	var j: String = an.lower
	player.set("velocity", Vector2(0.0, 300.0))
	an.step(player, 0.1)
	_check(j == "jump" and an.lower == "fall", "rising -> jump, falling -> fall")
	player.set("_swinging", true)
	player.set("_swing_t", 0.0)
	player.set("_on_floor", true)
	player.set("velocity", Vector2(150.0, 0.0))
	an.step(player, DT)
	_check(an.upper == "swing" and an.lower == "walk", "swinging while walking: legs walk, arms swing (doc §6.2)")
	player.set("_swinging", false)
	# ---- fallback without art
	PlayerBody.force_fallback = true
	body.call("setup", player.get("character"))
	_check(body.get("rig") == null and (player.get("sprite") as CanvasItem).visible, "no character art -> the procedural PlayerSprite draws (never a hole)")
	PlayerBody.force_fallback = false
	body.call("setup", player.get("character"))
	_check(body.get("rig") != null and not (player.get("sprite") as CanvasItem).visible, "art back -> the rig draws again")
