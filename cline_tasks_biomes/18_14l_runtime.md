# Task 14l-18 — Runtime: the player feels the biome

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c (the biome grid and `WorldData.biome_at`). Works before or after 14d (underground the tracker reports `BIOME_NONE` until 14d paints it). **One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §8 ("what a biome does while you play").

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

This task adds **reads only**. The world does not change while you play: no spreading, no conversion (`"spreads": false` everywhere; the evil biomes are a later pack).

| Hook | Where | What it does | Data (biomes.json) |
|---|---|---|---|
| Floor effects | `player.gd` `_horizontal()` | the block **under the feet** scales walk speed, acceleration and friction | `effects.floor_friction`, `effects.accel`, `effects.move_mult`, keyed by tile const name |
| Body effects | `player.gd` `_vertical()` | the biome **at the body** scales gravity and max fall speed | `effects.gravity_mult`, `effects.max_fall_mult` |
| Biome tracker | `scripts/entities/biome_tracker.gd`, a child "BiomeTracker" of the player | `biome_changed(old_id, new_id)` after a new biome has held for 1 s (the first one of a session at once) | — |
| Enemy pools | `enemy_spawner.gd` `_biome_for()` | the biome's `enemy_pool` when it is a key of `BIOME_POOLS`; a **surface** biome only decides in open air (`LAYER_SKY`), so its soil underground keeps the layer's pool | `enemy_pool` |
| Background | `sky_layer.gd` `current_biome()` | the surface biome's `background` key when it is a `BIOME_FILES` key | `background` |

The data that exists today:

| Biome | Effect |
|---|---|
| Frostreach, Rime Caverns | ice / ice stone: friction × 0.15, accel × 0.4 |
| Mirefen | mud / swamp grass: walk × 0.75 |
| Drowned Hollows, Rot Marsh | mud: walk × 0.75 |
| Space | gravity × 0.4, max fall × 0.6 |

- **Tile effects are merged over all biomes** (the smallest multiplier wins), so ice is slippery wherever it is, a block the player placed included. That is what players expect, and it means one lookup per step (a `PackedFloat32Array` by tile id), not a biome lookup plus a tile lookup.
- **Body effects belong to the biome** (Space is a biome, not a tile).
- Enemy pools and backgrounds name only keys the tree already has (`BIOME_POOLS`: verdant_hills, topsoil_caves, stonebeds, crystal_caverns, fungal_deeps, ash_halls, the_mouth; `BIOME_FILES`: verdant_hills, forest, desert, tundra, …). New enemies and new backgrounds per biome are other packs' work; when they add a key, the biome's entry starts using it with no code change.
- **Music, ambience, weather, Renown "discover"**: biomes.json carries `music` / `ambience` keys (existing audio keys, B2 checks) and the tracker emits `biome_changed`; **nothing listens yet**. The audio crossfade and the Renown award connect to the signal in their own packs. This task does not touch audio or Renown.
- Cost: two array reads and one `biome_at` (0.7 µs) per physics step.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "func _horizontal\|func _vertical\|velocity.x = move_toward\|velocity.y = minf" scripts/entities/player.gd
grep -n "const ACCEL\|const FRICTION\|const GRAVITY\|const MAX_FALL" scripts/entities/player.gd
grep -n "func _biome_for" -A8 scripts/combat/enemy_spawner.gd
grep -n "func current_biome" -A14 scripts/world/sky_layer.gd
grep -n "func biome_at\|func biome_id_at" scripts/world/world_data.gd
```
Expected: `_horizontal` ends with two `move_toward` lines (ACCEL, FRICTION); `_vertical` starts with the `minf(... GRAVITY * fall_k ...)` line; `_biome_for` begins with `var world: WorldData = Combat.world`; `current_biome` reads `_world._pick_biome(player_x, 0)`; `biome_at` / `biome_id_at` exist (task 06).

---

## STEP 1 — Create `scripts/world/biome_effects.gd`

```gdscript
class_name BiomeEffects
extends RefCounted

# ============================================================
#	Runtime biome effects (task 14l)
# ============================================================
#	Read-only lookups the player (and later enemies) ask every physics step.
#	Every number comes from data/biomes.json "effects":
#	  floor_friction {tile: mult}  FRICTION x mult while standing on that tile
#	  accel          {tile: mult}  ACCEL x mult while standing on that tile
#	  move_mult      {tile: mult}  walk speed x mult while standing on that tile
#	  gravity_mult   number        GRAVITY x this inside the biome (Space)
#	  max_fall_mult  number        MAX_FALL x this inside the biome
#	Tile effects are merged over every biome into one table, so ice is
#	slippery wherever it is (a block the player places included) and mud is
#	slow in Mirefen, Drowned Hollows and Rot Marsh alike. Body effects
#	(gravity) belong to the biome the player is in.
# ============================================================

static var _built: bool = false
static var _friction := PackedFloat32Array()		# by tile + 1, 1.0 = no effect
static var _accel := PackedFloat32Array()
static var _move := PackedFloat32Array()
static var _gravity := PackedFloat32Array()		# by biome num
static var _max_fall := PackedFloat32Array()


static func _ensure() -> void:
	if _built:
		return
	_built = true
	_friction.resize(257)
	_accel.resize(257)
	_move.resize(257)
	_friction.fill(1.0)
	_accel.fill(1.0)
	_move.fill(1.0)
	_gravity.resize(256)
	_max_fall.resize(256)
	_gravity.fill(1.0)
	_max_fall.fill(1.0)
	for v: Variant in BiomeData.all():
		var e: Dictionary = v
		var fx: Dictionary = e.get("effects", {})
		_merge(_friction, fx.get("floor_friction", {}))
		_merge(_accel, fx.get("accel", {}))
		_merge(_move, fx.get("move_mult", {}))
		var n := int(e["num"])
		_gravity[n] = float(fx.get("gravity_mult", 1.0))
		_max_fall[n] = float(fx.get("max_fall_mult", 1.0))


static func _merge(table: PackedFloat32Array, src: Dictionary) -> void:
	for k: Variant in src.keys():
		var t := BiomeData.tile(str(k))
		if t >= 0:
			table[t + 1] = minf(table[t + 1], float(src[k]))


static func friction_mult(floor_tile: int) -> float:
	_ensure()
	return _friction[floor_tile + 1] if floor_tile >= -1 and floor_tile < 256 else 1.0


static func accel_mult(floor_tile: int) -> float:
	_ensure()
	return _accel[floor_tile + 1] if floor_tile >= -1 and floor_tile < 256 else 1.0


static func move_mult(floor_tile: int) -> float:
	_ensure()
	return _move[floor_tile + 1] if floor_tile >= -1 and floor_tile < 256 else 1.0


static func gravity_mult(biome_num: int) -> float:
	_ensure()
	return _gravity[biome_num] if biome_num >= 0 and biome_num < 256 else 1.0


static func max_fall_mult(biome_num: int) -> float:
	_ensure()
	return _max_fall[biome_num] if biome_num >= 0 and biome_num < 256 else 1.0


# Reload after biomes.json changes (tests).
static func reset() -> void:
	_built = false
	_friction = PackedFloat32Array()
	_accel = PackedFloat32Array()
	_move = PackedFloat32Array()
	_gravity = PackedFloat32Array()
	_max_fall = PackedFloat32Array()
```

## STEP 2 — Create `scripts/entities/biome_tracker.gd`

```gdscript
extends Node
## Task 14l: which biome the player is in, with hysteresis.
##
## Added by player.gd as a child named "BiomeTracker". Every physics step it
## reads WorldData.biome_at() at the player's body; a new biome must hold for
## HOLD seconds before `biome_changed` fires, so walking along a wobbling
## border never flickers music or backgrounds. `current` is the biome num
## (WorldGenConfig.BIOME_NONE until the first one settles).
##
## Listeners (hooks, all optional): music and background crossfades (SkyLayer
## and the audio bus, when they read it), the Renown "discover biome" award,
## the enemy spawner (it asks WorldData directly). Nothing here changes the
## world; it only reports.

signal biome_changed(old_id: String, new_id: String)

const HOLD := 1.0

var current: int = WorldGenConfig.BIOME_NONE
var _candidate: int = WorldGenConfig.BIOME_NONE
var _held: float = 0.0


func current_id() -> String:
	return BiomeData.id_of(current) if current != WorldGenConfig.BIOME_NONE else ""


# Called by the player each physics step with the biome at its body.
func observe(num: int, delta: float) -> void:
	if num == current:
		_candidate = current
		_held = 0.0
		return
	if num != _candidate:
		_candidate = num
		_held = 0.0
	_held += delta
	# The first biome of a session settles at once: there is nothing to fade from.
	if _held >= HOLD or current == WorldGenConfig.BIOME_NONE:
		var old := current_id()
		current = num
		_held = 0.0
		biome_changed.emit(old, current_id())
```

## STEP 3 — `scripts/entities/player.gd`

```diff
--- a/scripts/entities/player.gd
+++ b/scripts/entities/player.gd
@@ -221,6 +221,11 @@
 
 func _ready() -> void:
 	_build()
+	# Task 14l: biome tracking (biome_changed, 1 s hysteresis).
+	var tracker := Node.new()
+	tracker.name = "BiomeTracker"
+	tracker.set_script(load("res://scripts/entities/biome_tracker.gd"))
+	add_child(tracker)
 	# Position was already derived from tile_pos by set_tile_pos(). Syncing back
 	# from the screen here would overwrite the spawn point, because the node has
 	# only just entered the tree and its transform is not authoritative yet.
@@ -373,22 +378,28 @@
 		speed *= float(fx.call("move_mult"))
 		if bool(fx.call("rooted")):
 			input = 0.0
+	# Task 14l: the block underfoot (ice slides, mud drags; data/biomes.json).
+	var under := _floor_tile()
+	speed *= BiomeEffects.move_mult(under)
 	if absf(input) > 0.01:
-		velocity.x = move_toward(velocity.x, input * speed, ACCEL * delta)
+		velocity.x = move_toward(velocity.x, input * speed, ACCEL * BiomeEffects.accel_mult(under) * delta)
 		# Guard the sign: a clamped axis could otherwise produce a zero here,
 		# and dir_from_facing reads a zero X as "facing right", which would snap
 		# the sprite back the instant the axis dipped inside its deadzone.
 		var dir: float = -1.0 if input < 0.0 else 1.0
 		facing = Vector2(dir, 0.0)
 	else:
-		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
+		velocity.x = move_toward(velocity.x, 0.0, FRICTION * BiomeEffects.friction_mult(under) * delta)
 
 
 func _vertical(delta: float) -> void:
 	var fx: Node = get_node_or_null("StatusEffects")
 	var jump_k: float = float(fx.call("jump_mult")) if fx != null else 1.0
 	var fall_k: float = float(fx.call("fall_mult")) if fx != null else 1.0
-	velocity.y = minf(velocity.y + GRAVITY * fall_k * delta, MAX_FALL * fall_k)
+	# Task 14l: low gravity in Space (data/biomes.json "space" effects).
+	var here := _biome_here(delta)
+	var grav_k := BiomeEffects.gravity_mult(here)
+	velocity.y = minf(velocity.y + GRAVITY * fall_k * grav_k * delta, MAX_FALL * fall_k * BiomeEffects.max_fall_mult(here))
 
 	if Input.is_action_just_pressed("jump"):
 		_jump_buffer = JUMP_BUFFER
@@ -410,6 +421,32 @@
 		velocity.y += GRAVITY * delta * 0.9
 
 
+# Task 14l: the solid block the feet rest on, T_AIR in mid-air. current_z is
+# sampled 1 px under the feet, so it is the floor tile when standing; the tile
+# below it is checked too so a step down mid-frame still reads the floor.
+func _floor_tile() -> int:
+	if world == null:
+		return Constants.T_AIR
+	var x := int(floor(tile_pos.x))
+	for z: int in [current_z, current_z - 1]:
+		var t := world.get_tile(x, 0, z)
+		if Constants.is_solid(t):
+			return t
+	return Constants.T_AIR
+
+
+# Task 14l: the biome at the player's body, fed to the BiomeTracker child
+# (biome_changed, 1 s hysteresis). Returns the raw biome num for this step.
+func _biome_here(delta: float) -> int:
+	if world == null:
+		return WorldGenConfig.BIOME_NONE
+	var n := world.biome_at(int(floor(tile_pos.x)), current_z)
+	var tracker: Node = get_node_or_null("BiomeTracker")
+	if tracker != null:
+		tracker.call("observe", n, delta)
+	return n
+
+
 func _status_force() -> Vector2:
 	var fx: Node = get_node_or_null("StatusEffects")
 	return fx.get("force") if fx != null else Vector2.ZERO
```

Keep the existing `StatusEffects` multipliers exactly where they are; the biome multipliers stack on top.

## STEP 4 — `scripts/combat/enemy_spawner.gd`: `_biome_for()`

```diff
--- a/scripts/combat/enemy_spawner.gd
+++ b/scripts/combat/enemy_spawner.gd
@@ -99,6 +99,17 @@
 	var world: WorldData = Combat.world
 	if world == null:
 		return "topsoil_caves"
+	# Task 14l: the biome's own enemy pool (data/biomes.json "enemy_pool"),
+	# when it names a pool this table has. A surface biome only decides in the
+	# open air above its ground; its soil underground keeps the layer's pool.
+	var num: int = world.biome_at(tx, -ty)
+	if num != WorldGenConfig.BIOME_NONE:
+		var e: Dictionary = BiomeData.by_num(num)
+		var surface_kind: bool = str(e.get("kind", "")) == "surface"
+		if not surface_kind or world.layer_at(tx, -ty) == WorldGenConfig.LAYER_SKY:
+			var pool_id: String = str(e.get("enemy_pool", ""))
+			if BIOME_POOLS.has(pool_id):
+				return pool_id
 	var layer: int = world.layer_at(tx, -ty)
 	match layer:
 		WorldGenConfig.LAYER_TOPSOIL:
```

Nothing else in the spawner changes (spawn rates, caps, timers, the boss rules).

## STEP 5 — `scripts/world/sky_layer.gd`: `current_biome()`

```diff
--- a/scripts/world/sky_layer.gd
+++ b/scripts/world/sky_layer.gd
@@ -329,7 +329,13 @@
 		return "verdant_hills"
 	var depth: int = depth_at(player_x, player_z)
 	if depth < SURFACE_BAND_DEPTH:
+		# Task 14l: the surface biome's own background key (data/biomes.json
+		# "background", always a BIOME_FILES key). Falls back to the old
+		# id -> name table for a world without biomes.json.
 		var id: int = int(_world._pick_biome(player_x, 0))
+		var bg: String = str(BiomeData.by_num(id).get("background", ""))
+		if BIOME_FILES.has(bg):
+			return bg
 		if id >= 0 and id < SURFACE_BIOME_NAMES.size():
 			return String(SURFACE_BIOME_NAMES[id])
 		return "verdant_hills"
```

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
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh gameplay_probe save_probe ui_probe worldgen_probe
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -c "SCRIPT ERROR"
```
- gameplay 82 / 0 (movement on stone, dirt and grass is byte-identical: every multiplier there is 1.0), save 86 / 0, ui 27 / 2 (pre-existing), worldgen 34 / 0.
- Boot: `0`.
- The probe for this task is task 19.

## COMMIT

```
Biomes 14l-18: runtime biome effects (ice, mud, Space gravity), BiomeTracker, spawner pools, backgrounds
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
