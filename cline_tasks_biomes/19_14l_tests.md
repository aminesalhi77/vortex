# Task 14l-19 — `tests/biome_effects_probe.gd`

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 18. **One Cline chat.**

---

## CONTEXT

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

There is no player scene in the tree (`find scenes -name '*.tscn'` lists main, the UI screens, dropped_item and treasure_chest; the player is built in code by `player.gd` `_build()`). So this probe boots `main.tscn` the way `gameplay_probe` does (a `GameSession.world_draft` with a fixed seed), waits 10 frames, then drives the real player by calling `_physics_process(1/60)` by hand. Test scripts compile before autoloads exist, so the player is handled as `Node2D` through `get` / `set` / `call`, never typed as `VortexPlayer`.

| # | Group | Check |
|---|---|---|
| 1 | lookups | ice and ice stone: friction × 0.15, accel × 0.4 |
| 2 | lookups | mud and swamp grass: walk × 0.75 |
| 3 | lookups | every other tile (and air) leaves movement alone |
| 4 | lookups | Space: gravity × 0.4, max fall × 0.6; every other biome × 1 |
| 5 | tracker | the first biome settles at once (`["", "verdant"]`) |
| 6 | tracker | flickering across a border for 1.5 s fires nothing |
| 7 | tracker | 0.95 s in a new biome is not enough |
| 8 | tracker | 1 s fires `biome_changed("verdant", "frostreach")` |
| 9 | player | the player has a BiomeTracker; at spawn it reports the spawn Verdant |
| 10 | player | let go at 240 px/s: on ice it slides > 3 × as far as on stone |
| 11 | player | holding "move right" 30 steps: on mud 60–85% of the distance on stone |
| 12 | player | a 12-step fall in Space covers < 60% of the same fall in the sky |
| 13 | spawner | under spawn (Rootways) → `topsoil_caves`; Verdant soil → `topsoil_caves`; open air → `verdant_hills` |

Two traps the probe documents in comments:
- Stepping physics by hand never ends the frame, so `Input.is_action_just_pressed` stays true and the motion code reads two presses as a double tap: a dodge roll. The walk test holds the roll's cooldown (`set_meta("dodge_cd", 999.0)`) so it measures walking only.
- The test strip (x 40–100 at the surface) is dug and placed through `WorldData.dig` / `place`, so it is an edit, exactly like a player building an ice floor; the merged tile table makes that slippery too.

Check 13 needs 14d's roots (Rootways under spawn). Before 14d, run it anyway: it fails on that line only, and passes once task 10 is in. If 14l is built before 14d, report that line as expected.

---

## STEP 0 — INVESTIGATE

```bash
sed -n 1,40p tests/gameplay_probe.gd
grep -n "world_draft" scripts/core/game_session.gd scripts/main.gd
grep -n "func find_spawn\|func dig\|func place" scripts/world/world_data.gd
grep -n "dodge_cd" scripts/entities/player_motion.gd | head -3
```

---

## STEP 1 — Create `tests/biome_effects_probe.gd`

```gdscript
extends SceneTree

# Biome runtime effects probe (task 14l).
# Run headless: godot --headless -s res://tests/biome_effects_probe.gd
#
# Test scripts compile before autoloads exist, so the player is driven through
# Node2D + get()/set()/call(), never typed as VortexPlayer.

const SEED := 20260227

var _pass := 0
var _fail := 0


var _main: Node = null
var _frame: int = 0


func _initialize() -> void:
	_lookup_checks()
	_tracker_checks()
	# Boot the real game, like gameplay_probe, for the player checks.
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(SEED), "seed_value": SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_player_checks()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _lookup_checks() -> void:
	_check(is_equal_approx(BiomeEffects.friction_mult(Constants.T_ICE), 0.15)
		and is_equal_approx(BiomeEffects.friction_mult(Constants.T_ICE_STONE), 0.15)
		and is_equal_approx(BiomeEffects.accel_mult(Constants.T_ICE), 0.4),
		"ice and ice stone: friction x0.15, accel x0.4 (from biomes.json)")
	_check(is_equal_approx(BiomeEffects.move_mult(Constants.T_MUD), 0.75)
		and is_equal_approx(BiomeEffects.move_mult(Constants.T_SWAMP_GRASS), 0.75),
		"mud and swamp grass: walk speed x0.75")
	_check(is_equal_approx(BiomeEffects.friction_mult(Constants.T_STONE), 1.0)
		and is_equal_approx(BiomeEffects.move_mult(Constants.T_GRASS), 1.0)
		and is_equal_approx(BiomeEffects.friction_mult(Constants.T_AIR), 1.0),
		"every other tile (and air) leaves movement alone")
	var space := BiomeData.num_of("space")
	_check(is_equal_approx(BiomeEffects.gravity_mult(space), 0.4) and is_equal_approx(BiomeEffects.max_fall_mult(space), 0.6)
		and is_equal_approx(BiomeEffects.gravity_mult(BiomeData.num_of("verdant")), 1.0)
		and is_equal_approx(BiomeEffects.gravity_mult(WorldGenConfig.BIOME_NONE), 1.0),
		"Space: gravity x0.4, max fall x0.6; everywhere else x1")


func _tracker_checks() -> void:
	var t: Node = load("res://scripts/entities/biome_tracker.gd").new()
	var events: Array = []
	t.connect("biome_changed", func(a: String, b: String) -> void: events.append([a, b]))
	var v := BiomeData.num_of("verdant")
	var f := BiomeData.num_of("frostreach")
	t.call("observe", v, 0.016)
	_check(events.size() == 1 and events[0] == ["", "verdant"], "the first biome settles at once (%s)" % str(events))
	for i in 30:
		t.call("observe", f if i % 2 == 0 else v, 0.05)
	_check(events.size() == 1, "flickering across a border for 1.5 s fires nothing (%d events)" % events.size())
	for i in 19:
		t.call("observe", f, 0.05)
	_check(events.size() == 1, "0.95 s in a new biome is not enough")
	t.call("observe", f, 0.06)
	_check(events.size() == 2 and events[1] == ["verdant", "frostreach"], "1 s in a new biome fires biome_changed(verdant, frostreach)")
	t.free()


func _player_checks() -> void:
	_main.set_process(false)
	var world: WorldData = _main.get("world")
	var p: Node2D = _main.get("player")
	var spawn := world.find_spawn()
	p.call("set_tile_pos", Vector2(float(spawn.x) + 0.5, float(spawn.z)))
	_step(p, 3)
	var tracker: Node = p.get_node_or_null("BiomeTracker")
	var here := str(tracker.call("current_id")) if tracker != null else "none"
	_check(tracker != null and (here == "verdant" or here == "rootways"),
		"the player has a BiomeTracker; at spawn it reports the spawn Verdant (%s)" % here)

	# Slide test: the same push, then let go, on stone and on ice.
	var dist_stone := _coast(p, world, Constants.T_STONE)
	var dist_ice := _coast(p, world, Constants.T_ICE)
	_check(dist_ice > dist_stone * 3.0, "letting go on ice slides %.1f px, on stone %.1f px (> 3x)" % [dist_ice, dist_stone])
	var dist_mud := _walk(p, world, Constants.T_MUD)
	var dist_dirt := _walk(p, world, Constants.T_STONE)
	_check(dist_mud < dist_dirt * 0.85 and dist_mud > dist_dirt * 0.6,
		"walking on mud covers %.1f px vs %.1f px on stone (x0.75)" % [dist_mud, dist_dirt])

	# Space: gravity x0.4. The same 12-step fall in the sky and in Space.
	var fall_sky := _fall(p, float(world.get_surface_z(spawn.x, 0) + 60))
	var fall_space := _fall(p, 3940.0)
	_check(fall_space > 0.0 and fall_space < fall_sky * 0.6,
		"a fall in Space covers %.1f px vs %.1f px in the sky below it (< 60%%)" % [fall_space, fall_sky])

	# The spawner asks the biome for its pool.
	var sp: Node = _main.get_node_or_null("EnemySpawner")
	if sp == null:
		sp = load("res://scripts/combat/enemy_spawner.gd").new()
	# Under spawn, below the rock line: Rootways, pool topsoil_caves. In the
	# soil above it (surface biome, underground) the layer decides: also
	# topsoil_caves. Deep in a region: its own pool.
	var deep_z := spawn.z - 100
	var pool := str(sp.call("_biome_for", spawn.x, -deep_z))
	var soil := str(sp.call("_biome_for", spawn.x, -(spawn.z - 20)))
	var air := str(sp.call("_biome_for", spawn.x, -(spawn.z + 3)))
	_check(world.biome_id_at(spawn.x, deep_z) == "rootways" and pool == "topsoil_caves" and soil == "topsoil_caves" and air == "verdant_hills",
		"the enemy spawner reads the biome's enemy_pool (%s -> %s; soil -> %s; open air -> %s)" % [world.biome_id_at(spawn.x, deep_z), pool, soil, air])


func _step(p: Node2D, n: int) -> void:
	for i in n:
		p.call("_physics_process", 1.0 / 60.0)


# A flat strip of `floor_tile` at x 40..100 with headroom; the player stands on it.
func _strip(p: Node2D, world: WorldData, floor_tile: int) -> void:
	var x := 70
	var z := world.get_surface_z(x, 0)
	for dx in range(-30, 31):
		world.dig(x + dx, 0, z)
		world.place(x + dx, 0, z, floor_tile)
		for dz in range(1, 6):
			world.dig(x + dx, 0, z + dz)
	p.call("set_tile_pos", Vector2(float(x - 25) + 0.5, float(z + 1)))
	p.set("velocity", Vector2.ZERO)
	_step(p, 6)


func _coast(p: Node2D, world: WorldData, floor_tile: int) -> float:
	_strip(p, world, floor_tile)
	p.set("velocity", Vector2(240.0, 0.0))
	var x0: float = p.position.x
	_step(p, 30)
	return absf(p.position.x - x0)


# Holds "move right" for 30 steps from rest.
func _walk(p: Node2D, world: WorldData, floor_tile: int) -> float:
	_strip(p, world, floor_tile)
	var x0: float = p.position.x
	# Stepping physics by hand never ends the frame, so is_action_just_pressed
	# stays true and reads as a double tap (a dodge roll). Hold the roll's
	# cooldown so this measures walking only.
	p.set_meta("dodge_cd", 999.0)
	Input.action_press("move_right")
	_step(p, 30)
	Input.action_release("move_right")
	return absf(p.position.x - x0)


func _fall(p: Node2D, z: float) -> float:
	p.call("set_tile_pos", Vector2(-20.5, z))
	p.set("velocity", Vector2.ZERO)
	_step(p, 2)
	var y0: float = p.position.y
	_step(p, 12)
	return p.position.y - y0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   %s" % label)
	else:
		_fail += 1
		print("  FAIL %s" % label)
```

## STEP 2 — Register it

`cline_tasks_biomes/run_tests_biomes.sh` already lists it (minimum 13). Add it to `cline_tasks/tools/run_tests.sh` too if your machine has that file.

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

```bash
godot --headless --path . --import
godot --headless -s res://tests/biome_effects_probe.gd
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh
```
- `PASS=13 FAIL=0` (~50 s, mostly world generation).
- Then the whole suite: every row of the table below.

## VERIFY

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh
```

Expected at the end of the whole pack (measured on a 2-core Linux VM, Godot 4.7.2):

| Probe | PASS / FAIL | Note |
|---|---|---|
| biome_probe | 30 / 0 | new (B1–B30) |
| biome_effects_probe | 13 / 0 | new (task 19) |
| worldgen_probe | 34 / 0 | baseline 34 |
| ore_probe | 28 / 1 | baseline 28 / 1 (OR26: 42 sfx .wav files missing, pre-existing) |
| cave_probe | 125 / 0 | baseline 125 |
| tiles_probe | 7 / 0 | baseline 7 |
| lighting_probe | 18 / 0 | baseline 18 |
| gameplay_probe | 82 / 0 | baseline 82 |
| save_probe | 86 / 0 | baseline 86 |
| smooth_probe | 4981 / 0 | baseline 4981 |
| ui_probe | 27 / 2 | baseline 27 / 2 (missing weapon icons, pre-existing) |
| weapons_probe | 11 / 2 | baseline 11 / 2 (missing weapon art, pre-existing) |
| boot (`main.tscn --quit-after 400`) | no SCRIPT ERROR | |

A task in the middle of the pack checks only its own lines (each file's VERIFY says which); probes for passes that do not exist yet print `SKIP`.

## COMMIT

```
Biomes 14l-19: tests/biome_effects_probe.gd (13 checks)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
