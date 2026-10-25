extends SceneTree

# ============================================================
#	Mounts pack probe:  godot --headless -s res://tests/mount_probe.gd
# ============================================================
# Data checks, then a real VortexPlayer riding real mounts in a small
# hand-built world (no generation): summon / dismount / box swap, each
# archetype's movement, abilities, damage interception, knockback, the water
# floor, digging, and the save keys. Prints PASS=n FAIL=m; exit code 1 on fail.
#
# -s scripts compile before the autoloads exist: nothing here is typed as
# VortexPlayer / MountController; nodes are Node2D + get()/call().

const W := 220
const G := 3600			# top solid tile of the test floor
const NEW_IDS: Array[String] = ["cloud_slime_jar", "barrow_snail_shell", "rime_wolf_fang", "brass_walker_key",
	"tumble_rock_stone", "obsidian_beetle_carapace", "living_book_tome", "spore_strider_cap", "crystal_bat_bell",
	"fire_horse_bridle", "flying_broom", "void_skiff_compass", "gnasher_collar"]
const NO_JUMP: Array[String] = ["iron_congregation_mount", "forgotten_king_mount"]
const NEW_FILES: Array[String] = ["res://scripts/entities/mount_def.gd", "res://scripts/entities/mount_registry.gd",
	"res://scripts/entities/mount_motion.gd", "res://scripts/entities/mount_controller.gd",
	"res://scripts/entities/mount_visual.gd", "res://scripts/fx/mount_fx.gd"]

var pass_n: int = 0
var fail_n: int = 0
var world: Object = null
var player: Node2D = null
var mount: Node = null


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		pass_n += 1
		print("  PASS  ", name)
	else:
		fail_n += 1
		print("  FAIL  ", name, ("  (" + detail + ")") if not detail.is_empty() else "")


func _run() -> void:
	print("[mount_probe]")
	_data_checks()
	_source_checks()
	await _runtime_checks()
	print("PASS=%d FAIL=%d" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


# ================================================================ data

func _data_checks() -> void:
	var ids: Array[String] = MountRegistry.all_ids()
	check("mounts.json: >= 37 valid profiles (37 shipped)", ids.size() >= 37, str(ids.size()))
	var bad_item: Array[String] = []
	var bad_box: Array[String] = []
	var bad_seat: Array[String] = []
	var bad_speed: Array[String] = []
	var bad_jump: Array[String] = []
	var tiers: Dictionary = {}
	var kinds: Dictionary = {}
	for id: String in ids:
		var d: MountDef = MountRegistry.get_def(id)
		var item: ItemDef = ItemRegistry.get_item(id)
		if item == null or item.category != "mount" or item.stack_size != 1:
			bad_item.append(id)
		if d.hitbox.x < 14.0 or d.hitbox.y < 44.0 or d.hitbox.x > 40.0 or d.hitbox.y > 72.0:
			bad_box.append(id)
		if -d.rider.y + 20.0 > d.hitbox.y:
			bad_seat.append(id)
		var top: float = maxf(d.speed, float(d.special.get("water_speed", 0.0)))
		if d.speed < 180.0 or top > 500.0:
			bad_speed.append(id)
		if (d.jump < 380.0 or d.jump > 650.0) and not (NO_JUMP.has(id) and d.jump == 0.0):
			bad_jump.append(id)
		tiers[d.tier] = int(tiers.get(d.tier, 0)) + 1
		kinds[d.archetype] = true
	check("every profile is a stack-1 'mount' item", bad_item.is_empty(), str(bad_item))
	check("hitboxes >= 14x44 and <= 40x72 (mounted height boost)", bad_box.is_empty(), str(bad_box))
	check("rider (seat + 20 px) fits inside the hitbox", bad_seat.is_empty(), str(bad_seat))
	check("speeds 180..500 px/s", bad_speed.is_empty(), str(bad_speed))
	check("jumps 380..650 (0 only for the two no-jump mounts)", bad_jump.is_empty(), str(bad_jump))
	check("all six archetypes used", kinds.size() == 6, str(kinds.keys()))
	var tier_ok: bool = true
	for t: int in range(1, 7):
		tier_ok = tier_ok and int(tiers.get(t, 0)) >= 4
	check("every tier has >= 4 mounts", tier_ok, str(tiers))
	var fh: MountDef = MountRegistry.get_def("fire_horse_bridle")
	check("Skeleton Fire Horse: T5 ground, fastest ground runner, fire trail + light",
		fh != null and fh.tier == 5 and fh.archetype == "ground" and fh.has_passive("trail_damage")
		and not (fh.fx.get("light", {}) as Dictionary).is_empty() and _fastest_ground() == "fire_horse_bridle")
	var missing_icon: Array[String] = []
	for id: String in NEW_IDS:
		if not ResourceLoader.exists("res://assets/items/%s.png" % id):
			missing_icon.append(id)
	check("13 new item icons exist", missing_icon.is_empty(), str(missing_icon))
	var missing_sheet: Array[String] = []
	for id: String in ids:
		if not ResourceLoader.exists(MountRegistry.get_def(id).sheet_path):
			missing_sheet.append(id)
	check("every profile has its worn sprite sheet", missing_sheet.is_empty(), str(missing_sheet))
	var rider_ok: bool = true
	for layer: String in ["skin", "cloth", "hair", "ink"]:
		rider_ok = rider_ok and ResourceLoader.exists("res://assets/sprites/mounts/rider_%s.png" % layer)
	check("rider layer sheets exist", rider_ok)
	var sheet_size_ok: bool = true
	for id: String in ids:
		var d2: MountDef = MountRegistry.get_def(id)
		if ResourceLoader.exists(d2.sheet_path):
			var tex: Texture2D = load(d2.sheet_path)
			sheet_size_ok = sheet_size_ok and tex.get_width() == d2.frame_size.x * d2.frames and tex.get_height() == d2.frame_size.y
	check("sheet sizes match frame x frames (16)", sheet_size_ok)
	var glow_ok: bool = true
	var anims_ok: bool = true
	for id: String in ids:
		var d3: MountDef = MountRegistry.get_def(id)
		var sh: Dictionary = d3.raw.get("sheet", {})
		var gp: String = str(sh.get("glow", ""))
		if not ResourceLoader.exists(gp):
			glow_ok = false
		else:
			var gt: Texture2D = load(gp)
			glow_ok = glow_ok and gt.get_width() == d3.frame_size.x * d3.frames and gt.get_height() == d3.frame_size.y
		var an: Dictionary = sh.get("anims", {})
		for k: String in ["idle", "run", "jump", "fall", "ability"]:
			var a: Array = an.get(k, [])
			anims_ok = anims_ok and a.size() == 3 and int(a[0]) + int(a[1]) <= d3.frames
	check("every sheet has a matching glowmask sheet", glow_ok)
	check("sheet anims (idle/run/jump/fall/ability) fit the 16 frames", anims_ok)
	var fx_missing: Array[String] = []
	for f: String in ["glow", "spark", "ember", "smoke_0", "smoke_3", "flame_0", "flame_3", "drop", "bubble", "leaf", "petal", "feather", "page", "shard", "glyph_0", "glyph_4"]:
		if not ResourceLoader.exists("res://assets/sprites/mounts/fx/%s.png" % f):
			fx_missing.append(f)
	check("fx particle textures exist", fx_missing.is_empty(), str(fx_missing))
	var recipes_ok: int = 0
	for r: Recipe in RecipeRegistry.get_all():
		if r.id.begins_with("mount_") and MountRegistry.has_mount(r.output_item_id) and Stations.is_valid(r.station):
			var inputs_ok: bool = true
			for inp: Dictionary in r.inputs:
				inputs_ok = inputs_ok and ItemRegistry.has_item(str(inp["item_id"]))
			if inputs_ok:
				recipes_ok += 1
	check(">= 13 mount recipes load with valid stations and inputs", recipes_ok >= 13, str(recipes_ok))
	var pools_ok: bool = true
	for t: int in range(1, 6):
		pools_ok = pools_ok and not MountRegistry.chest_pool(t).is_empty()
	check("chest pools for tiers 1-5", pools_ok)
	check("chest roll: deterministic, gated by CHEST_CHANCE",
		MountRegistry.chest_mount(2, 0.01, 0.5) == MountRegistry.chest_mount(2, 0.01, 0.5)
		and not MountRegistry.chest_mount(2, 0.01, 0.5).is_empty()
		and MountRegistry.chest_mount(2, 0.5, 0.5).is_empty())
	check("Constants.MOUNT_TILE_SETS soft + sand",
		Constants.in_mount_tile_set("soft", Constants.T_DIRT) and Constants.in_mount_tile_set("sand", Constants.T_SAND)
		and not Constants.in_mount_tile_set("soft", Constants.T_STONE))
	var pscript: GDScript = load("res://scripts/entities/player.gd")
	check("MountMotion.GRAVITY == VortexPlayer.GRAVITY",
		is_equal_approx(MountMotion.GRAVITY, float(pscript.get_script_constant_map().get("GRAVITY", -1.0))))


func _fastest_ground() -> String:
	var best: String = ""
	var top: float = 0.0
	for id: String in MountRegistry.all_ids():
		var d: MountDef = MountRegistry.get_def(id)
		if d.archetype == "ground" and d.speed > top:
			top = d.speed
			best = id
	return best


func _source_checks() -> void:
	var rng_hits: Array[String] = []
	var space_hits: Array[String] = []
	for path: String in NEW_FILES:
		var text: String = FileAccess.get_file_as_string(path)
		# Built from pieces so a repo-wide grep for the engine RNG stays clean.
		var rng_calls: Array[String] = ["rand" + "f(", "rand" + "i(", "rand" + "f_range(", "rand" + "i_range("]
		var uses_rng: bool = false
		for needle: String in rng_calls:
			uses_rng = uses_rng or text.contains(needle)
		if uses_rng:
			rng_hits.append(path)
		for line: String in text.split("\n"):
			if line.begins_with(" "):
				space_hits.append(path)
				break
	check("no engine RNG calls in mount scripts", rng_hits.is_empty(), str(rng_hits))
	check("mount scripts indent with tabs", space_hits.is_empty(), str(space_hits))


# ================================================================ runtime

func _build_world() -> Object:
	var g := WorldGrid.new()
	g.seed_value = 1
	g.size_name = "test"
	g.width = W
	g.height = WorldGenConfig.HEIGHT
	g.half_width = int(W / 2.0)
	g.min_x = -g.half_width
	g.max_x = W - g.half_width - 1
	g.tiles = PackedByteArray()
	g.tiles.resize(W * g.height)
	g.meta = PackedByteArray()
	g.meta.resize(W * g.height)
	g.walls = PackedByteArray()
	g.walls.resize(W * g.height)
	g.surface = PackedInt32Array()
	g.surface.resize(W)
	g.surface.fill(G)
	g.biome = PackedByteArray()
	g.biome.resize(W)
	for line: int in [G - 120, 3000, 2200, 1200, 400]:
		var a := PackedInt32Array()
		a.resize(W)
		a.fill(line)
		g.layer_lines.append(a)
	for x: int in range(g.min_x, g.max_x + 1):
		for z: int in range(G - 12, G + 1):
			g.set_tile(x, z, Constants.T_STONE)
	# fixtures (x: what)
	for x: int in range(-30, -23):
		g.set_tile(x, G + 4, Constants.T_STONE)			# low ceiling: player fits, mounts do not
	g.set_tile(-40, G + 1, Constants.T_DIRT)				# soft wall to dig
	g.set_tile(-40, G + 2, Constants.T_DIRT)
	g.set_tile(-40, G + 3, Constants.T_DIRT)
	g.set_tile(-40, G + 4, Constants.T_DIRT)
	g.set_tile(20, G + 1, Constants.T_STONE)				# 2-tile ledge
	g.set_tile(20, G + 2, Constants.T_STONE)
	for x: int in range(21, 26):
		g.set_tile(x, G + 1, Constants.T_STONE)
		g.set_tile(x, G + 2, Constants.T_STONE)
	for z: int in range(G + 1, G + 14):
		g.set_tile(40, z, Constants.T_STONE)				# 1-thick wall (phase)
		g.set_tile(60, z, Constants.T_STONE)				# climb wall
	for x: int in range(70, 86):						# water pool, surface at G
		for z: int in range(G - 4, G + 1):
			g.set_tile(x, z, Constants.T_WATER)
	return WorldData.new(1, "test", g)


func _spawn() -> void:
	var pscript: GDScript = load("res://scripts/entities/player.gd")
	player = pscript.new()
	player.set("world", world)
	player.call("set_tile_pos", Vector2(-60.5, float(G)))
	var pc: Node = (load("res://scripts/combat/player_combat.gd") as GDScript).new()
	pc.name = "PlayerCombat"
	player.add_child(pc)
	root.add_child(player)
	await _steps(3)
	mount = player.get_node_or_null("Mount")


func _steps(n: int) -> void:
	for i: int in n:
		await physics_frame


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await _steps(1)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)


func _release_all() -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down", "jump", "dodge"]:
		Input.action_release(a)


func _place(x: float, z: int = G) -> void:
	player.call("set_tile_pos", Vector2(x, float(z)))
	player.set("velocity", Vector2.ZERO)


func _give(id: String) -> void:
	(player.get("inventory") as Object).call("add_item", id, 1)


func _ride(id: String, x: float, z: int = G) -> bool:
	if bool(mount.call("is_active")):
		mount.call("dismount", false)
	mount.set("cooldown", 0.0)
	_place(x, z)
	await _steps(2)
	if (player.get("inventory") as Object).call("count_item", id) == 0:
		_give(id)
	mount.call("set_active", id)
	var ok: bool = bool(mount.call("summon"))
	await _steps(16)
	return ok


func _feet() -> Vector2:
	return player.position


func _runtime_checks() -> void:
	world = _build_world()
	await _spawn()
	check("player builds a Mount child", mount != null)
	if mount == null:
		return
	check("InputBindings: 'mount' defaults to R and is in the InputMap",
		int(InputBindings.DEFAULT_BINDINGS.get("mount", 0)) == KEY_R and InputMap.has_action("mount"))
	_release_all()

	# --- summon / refuse / dismount ------------------------------------
	_place(-60.5)
	await _steps(4)
	check("summon refused without a mount item", str(mount.call("summon_block_reason")) == "no mount item")
	await _ride("ridgeback_saddle", -60.5)
	var spr: Sprite2D = player.get("sprite")
	var body: CanvasItem = player.get("body")
	check("summon: riding Ridgeback", bool(mount.call("is_active")) and str(mount.call("riding_id")) == "ridgeback_saddle")
	var rb: Vector2 = MountRegistry.get_def("ridgeback_saddle").hitbox
	check("summon: box = mount hitbox (%dx%d)" % [int(rb.x), int(rb.y)], is_equal_approx(float(player.get("half_w")), rb.x * 0.5) and is_equal_approx(float(player.get("body_h")), rb.y))
	var rig_on: bool = body != null and bool(body.get("active"))
	check("summon: legacy sprite hidden, HD rig kept as the rider", not spr.visible and (body == null or body.visible == rig_on))
	var vis: Node2D = player.get_node_or_null("MountVisual")
	check("summon: MountVisual shown", vis != null and vis.visible)
	await _steps(3)
	if rig_on:
		var rig: Node2D = body.get("rig")
		var hip: Vector2 = (body as Node2D).position + rig.transform * (rig.call("anchor_local", "hip") as Vector2)
		var d4: MountDef = MountRegistry.get_def("ridgeback_saddle")
		check("rider rig: hip sits on the saddle seat", hip.distance_to(Vector2(d4.rider.x * signf(vis.scale.x if vis.scale.x != 0.0 else 1.0), d4.rider.y) + vis.position) < 2.5, str(hip) + " vs " + str(d4.rider))
		check("rider rig: straddle pose (seated lower body)", str(rig.get("lower_anim")) == MountVisual.STRADDLE_ANIM)
	_tap("mount")
	await _steps(3)
	check("mount key dismounts; box back to 14x44",
		not bool(mount.call("is_active")) and is_equal_approx(float(player.get("half_w")), 7.0) and is_equal_approx(float(player.get("body_h")), 44.0))
	check("dismount: rig/sprite restored", (body != null and body.visible) or spr.visible)
	await _steps(30)
	_place(-27.5)
	await _steps(4)
	check("summon refused under a low ceiling (no room)", str(mount.call("summon_block_reason")) == "no room")
	_place(-60.5)
	await _steps(3)
	_tap("mount")
	await _steps(16)
	check("mount key summons the active mount", bool(mount.call("is_active")))

	# --- ground speed ----------------------------------------------------
	await _ride("ridgeback_saddle", -98.5)
	var x0: float = _feet().x
	_press("move_right", true)
	await _steps(60)
	_press("move_right", false)
	var dist: float = _feet().x - x0
	check("ground: Ridgeback covers > 1 s of walking in 1 s", dist > 160.0, "%.0f px" % dist)
	check("ground: speed capped near profile (240 x 1.15 surface)", absf(float((player.get("velocity") as Vector2).x)) <= 240.0 * 1.15 + 1.0)

	# --- flying ----------------------------------------------------------
	await _ride("the_mouth_mount", -60.5)
	var y0: float = _feet().y
	_press("jump", true)
	await _steps(40)
	_press("jump", false)
	var risen: float = y0 - _feet().y
	await _steps(30)
	var vy_idle: float = (player.get("velocity") as Vector2).y
	check("flying: Rune Throne rises while Jump is held", risen > 120.0, "%.0f px" % risen)
	check("flying: holds altitude with no input", absf(vy_idle) < 5.0, "vy %.1f" % vy_idle)
	_press("move_down", true)
	await _steps(120)
	_press("move_down", false)
	await _steps(2)
	check("flying: descends and lands", bool(mount.get("grounded")))

	# --- hovering cap ------------------------------------------------------
	await _ride("living_book_tome", -60.5)
	_press("move_up", true)
	await _steps(150)
	_press("move_up", false)
	var alt: float = MountMotion.altitude(player, 34.0, false)
	check("hovering: Living Book stops at its 4-tile cap", alt <= 4.0 * 16.0 + 8.0 and alt >= 3.0 * 16.0, "%.0f px" % alt)

	await _ride("forgotten_king_mount", -60.5)
	await _steps(90)
	var alt2: float = MountMotion.altitude(player, 28.0, false)
	check("hovering: Glass Throne follows the ground at 2 tiles", absf(alt2 - 32.0) < 4.0, "%.1f px" % alt2)

	# --- bouncing ------------------------------------------------------
	await _ride("cloud_slime_jar", -60.5, G + 6)
	var bounced: bool = false
	for i: int in 90:
		await physics_frame
		if (player.get("velocity") as Vector2).y < -200.0:
			bounced = true
			break
	check("bouncing: Cloud Slime bounces off the floor by itself", bounced)

	# --- dashing ------------------------------------------------------
	await _ride("war_ram_horn", -98.5)
	await _tap("dodge")
	await _steps(2)
	var vx_dash: float = (player.get("velocity") as Vector2).x
	check("dashing: War Ram charge sets 520 px/s", absf(absf(vx_dash) - 520.0) < 1.0, "%.0f" % vx_dash)
	await _steps(30)
	check("dashing: speed falls back to <= profile speed after the dash",
		absf((player.get("velocity") as Vector2).x) <= 245.0 + 1.0)

	# --- double jump -----------------------------------------------------
	await _ride("dune_strider_saddle", -60.5)
	await _tap("jump")
	await _steps(14)
	await _tap("jump")
	await _steps(1)
	check("double jump: Dune Strider jumps again in the air", int(mount.get("air_jumps")) == 1 and (player.get("velocity") as Vector2).y < -300.0)
	await _steps(60)

	# --- damage: absorb, KO, knockback ---------------------------------------
	var pc: Node = player.get_node("PlayerCombat")
	var health: Object = pc.get("health")
	await _ride("obsidian_beetle_carapace", -60.5)
	health.set("hp", 100)
	var dealt: Array[int] = []
	for i: int in 3:
		health.call("grant_iframes", 0.0)
		health.set("_invuln_left", 0.0)
		dealt.append(int(health.call("take_damage", DamageInfo.make(20, DamageInfo.Team.ENEMY))))
	check("absorb: Obsidian Beetle takes the first 2 hits, the 3rd reaches the rider", dealt == [0, 0, 20], str(dealt))
	check("absorb: hits_left counts every hit (4 - 3 = 1)", int(mount.get("hits_left")) == 1)
	health.set("_invuln_left", 0.0)
	health.call("take_damage", DamageInfo.make(5, DamageInfo.Team.ENEMY))
	await _steps(2)
	check("KO: the 4th hit knocks the beetle out (12 s cooldown)",
		not bool(mount.call("is_active")) and float(mount.get("cooldown")) > 11.0)
	check("KO: Health.absorber cleared", health.get("absorber") == null)
	mount.set("cooldown", 0.0)
	await _ride("cloud_slime_jar", -60.5)
	health.set("_invuln_left", 0.0)
	health.call("take_damage", DamageInfo.make(5, DamageInfo.Team.ENEMY))
	await _steps(2)
	check("dismount on any hit: Cloud Slime (1 hit)", not bool(mount.call("is_active")))
	await _ride("brass_walker_key", -60.5)
	player.set("velocity", Vector2.ZERO)
	pc.call("apply_knockback", Vector2(300.0, -200.0))
	check("knockback immune: Brass Walker", (player.get("velocity") as Vector2) == Vector2.ZERO)
	await _ride("ridgeback_saddle", -60.5)
	pc.call("apply_knockback", Vector2(300.0, -200.0))
	check("knockback applies to a normal mount", (player.get("velocity") as Vector2) == Vector2(300.0, -200.0))
	await _steps(30)

	# --- special: water, blink, phase, step, dig, climb ---------------------
	await _ride("frozen_vigil_mount", 76.5, G + 3)
	await _steps(40)
	check("water walk: Steed stands on the water surface", absf(_feet().y - (-float(G) * 16.0 - 0.5)) < 1.0 and bool(player.get("_on_floor")),
		"y %.1f" % _feet().y)
	await _ride("tides_of_vael_mount", 76.5, G + 3)
	await _steps(20)
	_press("move_right", true)
	await _steps(30)
	_press("move_right", false)
	check("water ride: Wreck Raft runs at water speed on water", absf((player.get("velocity") as Vector2).x) > 300.0)
	await _steps(30)

	await _ride("first_visitor_mount", -60.5)
	player.set("facing", Vector2.RIGHT)
	var bx: float = _feet().x
	await _tap("dodge")
	await _steps(2)
	check("blink: Void Ring jumps 6 tiles ahead", absf(_feet().x - bx - 96.0) < 1.0, "%.1f" % (_feet().x - bx))

	await _ride("the_silence_mount", 37.5)
	_press("move_right", true)
	await _steps(20)
	_press("move_right", false)
	await _tap("dodge")
	await _steps(2)
	check("phase: The Door steps through a 1-tile wall", _feet().x > 41.0 * 16.0, "%.1f" % _feet().x)

	await _ride("warden_mount", 17.5)
	_press("move_right", true)
	await _steps(40)
	_press("move_right", false)
	check("tall step: Rootstrider walks up a 2-tile ledge", _feet().y <= -float(G + 2) * 16.0 + 0.1 and _feet().x > 20.0 * 16.0, "%s" % _feet())

	await _ride("deepwyrm_whistle", -43.5)
	_press("move_right", true)
	await _steps(60)
	_press("move_right", false)
	check("dig: Deepwyrm burrows through the soft wall", int(world.call("get_tile", -40, 0, G + 1)) == Constants.T_AIR
		and int(world.call("get_tile", -40, 0, G + 3)) == Constants.T_AIR)

	await _ride("spore_beetle_horn", 57.5)
	var cy: float = _feet().y
	_press("move_right", true)
	await _steps(40)
	_press("move_right", false)
	check("wall climb: Spore Beetle climbs the wall", cy - _feet().y > 64.0 and bool(mount.get("climbing")), "%.0f px" % (cy - _feet().y))
	await _tap("jump")
	await _steps(3)
	check("wall climb: Jump kicks off the wall", not bool(mount.get("climbing")) and (player.get("velocity") as Vector2).x < 0.0)
	await _steps(60)

	# --- fire horse trail + fx cap ------------------------------------------
	await _ride("fire_horse_bridle", -98.5)
	_press("move_right", true)
	await _steps(50)
	_press("move_right", false)
	var fx: Node = player.get_node("MountFx")
	check("Skeleton Fire Horse leaves burning hazard flames", (fx.call("hazard_rects") as Array).size() > 3)
	check("Skeleton Fire Horse reaches > 380 px/s at full gallop", absf((player.get("velocity") as Vector2).x) > 380.0)
	check("fx particles capped", int(fx.call("count")) <= MountFx.MAX_PARTS)

	# --- death, ghost, save state ---------------------------------------------
	var combat: Node = root.get_node_or_null("Combat")
	if combat != null:
		combat.emit_signal("player_died")
		await _steps(2)
		check("death dismounts without a KO cooldown", not bool(mount.call("is_active")) and float(mount.get("cooldown")) < 1.0)
	mount.call("set_active", "flying_broom")
	var st: Dictionary = mount.call("get_state")
	check("get_state: active + unlocked", str(st["active_mount"]) == "flying_broom" and (st["mounts_unlocked"] as Array).has("ridgeback_saddle"))
	mount.call("load_state", "", [])
	check("old save (no keys): nothing active", str(mount.get("active_id")) == "")
	var game := Node.new()
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar player: Node = null\nvar player_combat: Node = null\n"
	gs.reload()
	game.set_script(gs)
	game.set("player", player)
	SaveManager.apply_player_state(game, {"active_mount": "gnasher_collar", "mounts_unlocked": ["gnasher_collar", "nope"]})
	check("SaveManager restores active_mount + mounts_unlocked (unknown ids dropped)",
		str(mount.get("active_id")) == "gnasher_collar" and not (mount.get("unlocked") as Array).has("nope"))
	SaveManager.apply_player_state(game, {})
	check("SaveManager: a save without the keys loads with no active mount", str(mount.get("active_id")) == "")
	game.free()
	_release_all()
