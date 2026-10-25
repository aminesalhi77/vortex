extends Node
## Autoload "Bosses". Owns everything around the 16 bosses that is not one
## boss's own AI:
##   - summoning (summon items, the Altar of Calling, natural spawn conditions)
##     with the tier-coloured warning line and the rise-from-the-ground intro
##   - the fight: music + stingers (BossAudio), boss bar / statuses / subtitles
##     (BossHUD), screen effects (ScreenFX), speech bubbles, dynamic lights,
##     screen shake, and the player's status effects (StatusEffects)
##   - the result: loot, defeat flags, unlock toasts, ore waking, save file
##   - a 20-minute day clock (the game has no other clock yet)
## Boss AIs only call the small API in the "used by Boss" section.

signal boss_started(boss: Node2D)
signal boss_ended(id: String, won: bool)
signal boss_flag_changed(id: String)

const SAVE_FMT := "user://vortex_bosses_%d.json"
const DAY_SECONDS := 1200.0          # 1 real minute = 1 game hour, 20-hour day
const SUMMON_DELAY := 2.6            # warning line -> the boss rises
const ORE_GATING := true             # false = every ore can be mined from the start
const TIER_COLORS := [Color("#FFFFFF"), Color("#FFD84A"), Color("#FF4A3D")]

## Ore tiles stay "asleep" (unminable) until their boss falls (bible: unlocks.ore).
## Silver, sporesteel, emberite and vortexium have no tiles yet; their gates are
## listed in docs/bosses/BOSS_BIBLE.md and slot in here when those tiles exist.
var ORE_GATE := {
	Constants.T_IRON: "buried_king", Constants.T_IRON_EXPOSED: "buried_king",
	Constants.T_GOLD: "rotmother", Constants.T_GOLD_EXPOSED: "rotmother",
	Constants.T_CRYSTAL: "frozen_vigil", Constants.T_CRYSTAL_EXPOSED: "frozen_vigil",
	Constants.T_OBSIDIAN: "mouths_keeper", Constants.T_OBSIDIAN_EXPOSED: "mouths_keeper",
}

## Altar of Calling item costs (HP % comes from the bible's altar_cost text).
const ALTAR_ITEMS := {
	"buried_king": {"copper_coin": 50}, "choir": {"silver_coin": 2}, "rotmother": {"glow_mushroom": 10},
	"mouths_keeper": {"ember_core": 5}, "warden": {"wood": 20}, "iron_congregation": {"iron_bar": 10},
	"frozen_vigil": {"candle": 1}, "drowned_choir": {"raw_fish": 10}, "first_visitor": {"silver_coin": 20},
	"the_mouth": {"gold_coin": 1}, "grinning_trader": {"silver_coin": 5}, "hive_mother": {"honey_jar": 5},
	"singed_one": {"torch": 10}, "the_silence": {"copper_coin": 1}, "tides_of_vael": {"raw_fish": 10},
	"forgotten_king": {"crystal_shard": 10},
}

## Natural spawns: when every rule holds (checked every 2 s) an undefeated boss
## comes on its own, at most once per game day. Counters that need systems the
## game doesn't have yet (fishing, hunger, NPC shops) are left out here; the full
## lists are in the bible. band = depth below the local surface (<10 = surface).
const NATURAL := {
	"buried_king": {"band": [40, 60], "need": {"mined_stone": 300}, "carry": {"skull": 1}},
	"choir": {"band": [100, 200], "need": {"mined_crystal": 40, "kills@choir": 15}, "still": 10.0},
	"rotmother": {"band": [280, 420], "need": {"mined_mushroom": 60}, "time": "night"},
	"mouths_keeper": {"band": [620, 780], "need": {"kills@mouths_keeper": 30}, "carry": {"ember_core": 5}},
	"warden": {"band": [-60, 9], "need": {"trees": 150}, "time": "dawn"},
	"iron_congregation": {"band": [160, 240], "need": {"kills@iron_congregation": 25}, "carry": {"skull": 5}},
	"frozen_vigil": {"band": [-60, 9], "need": {"mined_snow": 50}, "time": "after_midnight"},
	"drowned_choir": {"band": [540, 660], "need": {"kills@drowned_choir": 20}, "defeated": ["choir"]},
	"first_visitor": {"band": [840, 900], "need": {"deaths_deep": 3}, "defeated": ["buried_king", "choir", "rotmother", "frozen_vigil", "mouths_keeper", "drowned_choir"]},
	"the_mouth": {"band": [900, 99999], "still": 60.0, "defeated": ["first_visitor"]},
	"grinning_trader": {"band": [-60, 500], "carry": {"silver_coin": 50}, "time": "newmoon"},
	"hive_mother": {"band": [320, 480], "need": {"kills@hive_mother": 50}},
	"singed_one": {"band": [760, 880], "need": {"torches": 100}, "dark": 20.0},
	"the_silence": {"band": [-60, 99999], "dark": 30.0, "still": 30.0, "carry": {"silent_note": 1}},
	"tides_of_vael": {"band": [-60, 9], "need": {"mined_sand": 200}, "time": "night"},
	"forgotten_king": {"band": [140, 220], "time": "midnight", "carry": {"choir_shard": 3}, "defeated": ["choir"]},
}

var defeated: Dictionary = {}       # id -> times beaten
var counters: Dictionary = {}       # "mined_stone" -> n ...
var natural_day: Dictionary = {}    # id -> last game day it came on its own
var altar_day: int = -99
var clock: float = 120.0            # seconds into the current day (starts 2:00, morning)
var day: int = 0
var active: Node2D = null           # the boss being fought
var pending: Dictionary = {}        # summon in progress: {id, t, at}
var hud: BossHUD
var fx: ScreenFX
var audio: BossAudio
var test_mode: bool = false         # probes: no save file, no natural spawns

var _seed: int = -1
var _still_t: float = 0.0
var _dark_t: float = 0.0
var _last_ppos: Vector2 = Vector2.ZERO
var _natural_t: float = 0.0
var _shake: float = 0.0
var _shake_t: float = 0.0
var _say_t: float = 0.0
var _say_idx: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _bubbles: Dictionary = {}
var _hud_hidden: bool = false
var _save_dirty: bool = false
var _save_t: float = 0.0
var _lights_used: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()
	# Headless probes (godot -s res://tests/...) never read or write the save
	# file and never get natural spawns, so every test starts from zero.
	for a: String in OS.get_cmdline_args():
		if a.begins_with("res://tests/"):
			test_mode = true
	fx = ScreenFX.new()
	fx.name = "ScreenFX"
	add_child(fx)
	hud = BossHUD.new()
	hud.name = "BossHUD"
	add_child(hud)
	audio = BossAudio.new()
	audio.name = "BossAudio"
	add_child(audio)
	Combat.hit_landed.connect(_on_hit_landed)
	Combat.enemy_killed.connect(_on_enemy_killed)
	Combat.player_died.connect(_on_player_died)


# ================================================================ frame

func _physics_process(delta: float) -> void:
	_tick_clock(delta)
	_ensure_world()
	var pcn: Node2D = Combat.player_combat
	var st: StatusEffects = status()
	if pcn != null and st == null and is_instance_valid(pcn) and pcn.get_parent() != null:
		st = StatusEffects.new()
		st.name = "StatusEffects"
		pcn.get_parent().add_child(st)
	if pcn != null and st != null:
		var h: Health = pcn.get("health")
		h.incoming_mult = st.incoming_mult()
		h.defense_bonus = st.defense_bonus()
		if "heal_mult" in h:
			h.set("heal_mult", st.heal_mult())
		if "cast_blocked" in pcn:
			pcn.set("cast_blocked", not st.can_cast())
	_tick_pending(delta)
	_tick_erased(delta)
	_tick_placed(delta)
	_tick_player_watch(delta)
	_tick_shake(delta)
	_tick_screen(st)
	if _say_t > 0.0:
		_say_t -= delta
	if active != null and not is_instance_valid(active):
		active = null
	if _save_dirty:
		_save_t -= delta
		if _save_t <= 0.0:
			save()


func _ensure_world() -> void:
	if Combat.world == null:
		return
	var s: int = Combat.world.seed_value
	if s != _seed:
		_seed = s
		load_progress()


func _tick_clock(delta: float) -> void:
	clock += delta
	if clock >= DAY_SECONDS:
		clock -= DAY_SECONDS
		day += 1
		_mark_dirty()


## Game hours 0-20: 0-6 dawn, 6-18 day, 18-20 dusk, 20-0 night (midnight 0 or 20 wrapped)
func hour() -> float:
	return clock / 60.0


func time_name() -> String:
	var h: float = hour()
	if h >= 20.0 or h < 6.0:
		return "Night"
	if h < 18.0:
		return "Day"
	if h < 20.0:
		return "Dusk"
	return "Dawn"


func is_night() -> bool:
	return hour() >= 20.0 or hour() < 6.0


func is_day() -> bool:
	return hour() >= 6.0 and hour() < 18.0


func is_dusk() -> bool:
	return hour() >= 18.0 and hour() < 20.0


func is_dawn() -> bool:
	return hour() >= 0.0 and hour() < 6.0


func is_new_moon() -> bool:
	return is_night() and day % 8 == 7


func clock_text() -> String:
	var h: int = int(hour())
	var m: int = int(fmod(clock, 60.0))
	return "Day %d  %02d:%02d  %s%s" % [day + 1, h, m, time_name(), "  (new moon)" if is_new_moon() else ""]


# ================================================================ player access

func player() -> Node2D:
	var pcn: Node2D = Combat.player_combat
	if pcn == null or not is_instance_valid(pcn):
		return null
	return pcn.get_parent() as Node2D


func status() -> StatusEffects:
	var p: Node2D = player()
	if p == null:
		return null
	return p.get_node_or_null("StatusEffects") as StatusEffects


func inventory() -> PlayerInventory:
	var p: Node2D = player()
	if p == null or not ("inventory" in p):
		return null
	return p.get("inventory") as PlayerInventory


## Depth below the local surface at a screen position (negative = in the sky).
func depth_at(pos: Vector2) -> int:
	if Combat.world == null:
		return 0
	var tx: int = floori(pos.x / Combat.TILE)
	var z: int = int(roundf(-pos.y / Combat.TILE))
	return Combat.world.get_surface_z(tx, 0) - z


func player_depth() -> int:
	var p: Node2D = player()
	return depth_at(p.global_position) if p != null else 0


func is_defeated(id: String) -> bool:
	return int(defeated.get(id, 0)) > 0


func carrying(item_id: String) -> int:
	var inv: PlayerInventory = inventory()
	return inv.count_item(item_id) if inv != null else 0


# ================================================================ used by Boss / BossHealth / StatusEffects

func status_apply(id: String, src: Node = null) -> void:
	var st: StatusEffects = status()
	if st != null:
		st.apply(id, src)


func status_pull(to: Variant, speed: float, t: float) -> void:
	var st: StatusEffects = status()
	if st != null:
		st.add_pull(to, speed, t)


func status_push(v: Vector2, t: float) -> void:
	var st: StatusEffects = status()
	if st != null:
		st.add_push(v, t)


## Accessories (carried anywhere in the inventory - there is no equip slot yet)
## make you immune to their boss's signature effects.
func player_immune(effect_id: String) -> bool:
	for id: String in BossData.ids():
		var b: Dictionary = BossData.get_boss(id)
		if not (b.get("effects", {}) as Dictionary).has(effect_id):
			continue
		var acc: String = String(((b.get("loot", {}) as Dictionary).get("accessory", {}) as Dictionary).get("id", ""))
		if acc != "" and carrying(acc) > 0:
			return true
	return false


func player_outgoing_mult() -> float:
	var st: StatusEffects = status()
	return st.outgoing_mult() if st != null else 1.0


func player_can_attack() -> bool:
	var st: StatusEffects = status()
	return st == null or st.can_attack()


func reflect_to_player(dmg: int, src: Node2D) -> void:
	if dmg <= 0 or Combat.player_combat == null:
		return
	var away: float = signf(Combat.player_combat.global_position.x - src.global_position.x)
	Combat.hit(Combat.player_combat, DamageInfo.make(dmg, DamageInfo.Team.ENEMY, Vector2(away * 160.0, -100.0), src))
	Combat.spawn_ring(src.global_position + Vector2(0, -40), 30.0, Color(1, 0.9, 0.5), 0.2)


func play_sfx(id: String, slot: String, pos: Vector2) -> void:
	var b: Dictionary = BossData.get_boss(id)
	var path: String = String((b.get("sfx", {}) as Dictionary).get(slot, ""))
	if path != "":
		audio.play_at(path, pos, -2.0 if slot in ["roar", "phase", "death"] else -6.0)


func fx_flash(color: Color, t: float) -> void:
	fx.flash(color, t)


var _dark_extra: float = 0.0
var _dark_left: float = 0.0


## Lights out (Burnout, Erase Light, The Quiet): darkens the screen edges for t seconds.
func darkness(strength: float, t: float) -> void:
	_dark_extra = maxf(_dark_extra if _dark_left > 0.0 else 0.0, strength)
	_dark_left = maxf(_dark_left, t)


func shake(px: float, t: float) -> void:
	if px >= _shake:
		_shake = px
		_shake_t = t


## Dialogue. kind: intro, taunt, hit, low, phase, enrage, revive, player_death, death.
func say(boss: Node2D, kind: String, index: int = -1) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var id: String = String(boss.get("id"))
	var lines: Array = ((BossData.get_boss(id).get("dialogue", {}) as Dictionary).get(kind, []) as Array)
	if lines.is_empty():
		return
	var priority: bool = not (kind in ["taunt", "hit"])
	if not priority and _say_t > 0.0:
		return
	var key: String = id + ":" + kind
	var i: int = index
	if i < 0:
		i = int(_say_idx.get(key, 0))
		_say_idx[key] = i + 1
	var line: String = String(lines[clampi(i, 0, lines.size() - 1)] if index >= 0 else lines[i % lines.size()])
	_say_t = 3.5 + line.length() * 0.035
	var col: Color = tier_color(id)
	_show_bubble(boss, line, col)
	hud.subtitle(BossData.display_name(id), line, col)
	var voice: String = String(BossData.get_boss(id).get("voice", ""))
	if voice != "":
		audio.voice(voice, boss.global_position, line.length())


func boss_light(boss: Node2D) -> void:
	var r: WorldRenderer = _renderer()
	if r == null:
		return
	var key: String = "boss_%d" % boss.get_instance_id()
	var col: Color = boss.get("light_color")
	var rad: float = float(boss.get("light_tiles"))
	if bool(boss.get("telegraphing")):
		rad *= 1.6
	var strength: float = 0.0 if bool(boss.get("hidden_body")) else 0.95
	var c: Vector2 = (boss as Boss).center()
	r.set_dynamic_light(key, Vector2(c.x / Combat.TILE, -c.y / Combat.TILE), col, rad, strength)
	_lights_used[key] = true


## Extra light for parts and effects (lanterns, Watcher eyes, the singers).
func light_at(key: String, pos: Vector2, col: Color, radius_tiles: float, strength: float = 0.9) -> void:
	var r: WorldRenderer = _renderer()
	if r != null:
		r.set_dynamic_light(key, Vector2(pos.x / Combat.TILE, -pos.y / Combat.TILE), col, radius_tiles, strength)
		_lights_used[key] = true


func clear_light(key: String) -> void:
	var r: WorldRenderer = _renderer()
	if r != null:
		r.clear_dynamic_light(key)
	_lights_used.erase(key)


func boss_despawned(boss: Node2D, reason: String) -> void:
	var id: String = String(boss.get("id"))
	_clear_boss_lights()
	restore_erased_now()
	audio.stop_music(2.0)
	if reason == "player_died":
		audio.stinger("res://assets/audio/music/bosses/defeat_drone.ogg", -8.0)
	hud.end_fight()
	if reason != "deal":
		hud.toast("%s %s" % [BossData.display_name(id), "has claimed the field." if reason == "player_died" else "lost interest in you."], Color(0.8, 0.8, 0.85))
	var st: StatusEffects = status()
	if st != null:
		st.clear_fight()
	if active == boss:
		active = null
	boss_ended.emit(id, false)


func boss_dying(boss: Node2D) -> void:
	audio.stop_music(1.2)
	fx.flash(Color(1, 1, 1), 0.25)
	shake(10.0, 1.2)
	hud.boss_dying()


func boss_defeated(boss: Node2D) -> void:
	var id: String = String(boss.get("id"))
	var first: bool = not is_defeated(id)
	defeated[id] = int(defeated.get(id, 0)) + 1
	_mark_dirty()
	save()
	_clear_boss_lights()
	restore_erased_now()
	audio.stinger("res://assets/audio/music/bosses/stingers/victory_stinger.ogg", -4.0)
	var st: StatusEffects = status()
	if st != null:
		st.clear_fight()
	var drops: Array = roll_loot(id, first)
	var pocket: int = int(boss.get("pocketed"))
	if pocket > 0:
		drops.append_array(_coins(pocket))
	Combat.enemy_killed.emit(boss, drops)
	hud.end_fight()
	hud.victory(BossData.display_name(id), tier_color(id))
	if first:
		_announce_unlocks(id)
	if active == boss:
		active = null
	boss_flag_changed.emit(id)
	boss_ended.emit(id, true)


# ================================================================ world edits (Bridge Break, Erase Ground, Erase Light)

var _erased: Array = []             # [{cell: Vector3i, tile: int, t: float}]


## Removes breakable tiles (screen-tile coords tx, ty) for `seconds`, then puts
## them back (later, if the player is standing in the gap). Returns how many.
func erase_tiles(cells: Array, seconds: float) -> int:
	var w: WorldData = Combat.world
	if w == null:
		return 0
	var n: int = 0
	for c: Variant in cells:
		var v: Vector2i = c
		var cell := Vector3i(v.x, 0, -v.y)
		var tile: int = w.get_tile(cell.x, 0, cell.z)
		if tile == Constants.T_AIR or tile == Constants.T_TORCH or not Constants.is_breakable(tile):
			continue
		if w.dig(cell.x, 0, cell.z):
			_erased.append({"cell": cell, "tile": tile, "t": seconds})
			_tile_edited(cell)
			n += 1
	return n


## Torches within radius tiles go out and drop as items (The Silence).
func snuff_torches(center: Vector2, radius_tiles: int) -> int:
	var w: WorldData = Combat.world
	if w == null:
		return 0
	var cx: int = floori(center.x / Combat.TILE)
	var cz: int = int(roundf(-center.y / Combat.TILE))
	var n: int = 0
	for dz in range(-radius_tiles, radius_tiles + 1):
		for dx in range(-radius_tiles, radius_tiles + 1):
			if dx * dx + dz * dz > radius_tiles * radius_tiles:
				continue
			var cell := Vector3i(cx + dx, 0, cz + dz)
			if w.get_tile(cell.x, 0, cell.z) == Constants.T_TORCH and w.dig(cell.x, 0, cell.z):
				_tile_edited(cell)
				var m: Node = main_scene()
				if m != null and m.has_method("_spawn_drop"):
					m.call("_spawn_drop", "torch", cell)
				n += 1
	return n


func _tile_edited(cell: Vector3i) -> void:
	var m: Node = main_scene()
	if m == null:
		return
	var r: WorldRenderer = _renderer()
	if r != null:
		r.notify_tile_edited(cell)
	var cm: Variant = m.get("chunk_manager") if "chunk_manager" in m else null
	if cm != null:
		(cm as ChunkManager).notify_tile_changed(cell.x, cell.z)


func _tick_erased(delta: float) -> void:
	if _erased.is_empty():
		return
	var pr: Rect2 = Combat.player_combat.call("hurt_rect") if Combat.player_combat != null else Rect2()
	for i in range(_erased.size() - 1, -1, -1):
		var e: Dictionary = _erased[i]
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) > 0.0:
			continue
		var cell: Vector3i = e["cell"]
		if Constants.tile_rect(cell.x, cell.z).intersects(pr):
			e["t"] = 0.5
			continue
		if Combat.world != null and Combat.world.place(cell.x, 0, cell.z, int(e["tile"])):
			_tile_edited(cell)
		_erased.remove_at(i)


## Temporary blocks (Ice Pillars, Coral Growth): placed into air, removed after
## `seconds`. Cells inside the player are skipped. Returns how many were placed.
func place_temp_tiles(cells: Array, tile: int, seconds: float) -> int:
	var w: WorldData = Combat.world
	if w == null:
		return 0
	var pr: Rect2 = Combat.player_combat.call("hurt_rect") if Combat.player_combat != null else Rect2()
	var n: int = 0
	for c: Variant in cells:
		var v: Vector2i = c
		var cell := Vector3i(v.x, 0, -v.y)
		if Constants.tile_rect(cell.x, cell.z).intersects(pr.grow(1.0)):
			continue
		if w.place(cell.x, 0, cell.z, tile):
			_placed.append({"cell": cell, "t": seconds})
			_tile_edited(cell)
			n += 1
	return n


var _placed: Array = []


func _tick_placed(delta: float) -> void:
	for i in range(_placed.size() - 1, -1, -1):
		var e: Dictionary = _placed[i]
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			var cell: Vector3i = e["cell"]
			if Combat.world != null and Combat.world.dig(cell.x, 0, cell.z):
				_tile_edited(cell)
			_placed.remove_at(i)


func restore_erased_now() -> void:
	for e: Dictionary in _placed:
		e["t"] = 0.0
	for e: Dictionary in _erased:
		e["t"] = 0.0


# ================================================================ loot

func roll_loot(id: String, first: bool) -> Array:
	var b: Dictionary = BossData.get_boss(id)
	var loot: Dictionary = b.get("loot", {})
	var out: Array = []
	var key: Dictionary = loot.get("key", {})
	if not key.is_empty() and (first or carrying(String(key["id"])) == 0):
		out.append({"id": String(key["id"]), "count": 1})
	var coins: Array = loot.get("coins", [0, 0])
	if int(coins[1]) > 0:
		out.append_array(_coins(_rng.randi_range(int(coins[0]), int(coins[1]))))
	var mine: String = _player_class()
	for w: Variant in loot.get("weapons", []):
		var wd: Dictionary = w
		if String(wd["cls"]) == mine or _rng.randf() < 0.25:
			out.append({"id": String(wd["id"]), "count": 1})
	var armor: Dictionary = loot.get("armor", {})
	if not armor.is_empty() and _rng.randf() < 0.15:
		var pieces: Array = armor.get("pieces", [])
		if not pieces.is_empty():
			out.append({"id": String((pieces[_rng.randi() % pieces.size()] as Array)[0]), "count": 1})
	for slot: String in ["accessory", "pet", "mount"]:
		var chance: float = float({"accessory": 0.10, "pet": 0.05, "mount": 0.03}[slot])
		var e: Dictionary = loot.get(slot, {})
		if not e.is_empty() and _rng.randf() < chance:
			out.append({"id": String(e["id"]), "count": 1})
	for v: Variant in loot.get("vanity", []):
		if _rng.randf() < 0.01:
			out.append({"id": String((v as Dictionary)["id"]), "count": 1})
	for m: Variant in loot.get("materials", []):
		var md: Dictionary = m
		var amt: Array = md.get("amount", [1, 1])
		out.append({"id": String(md["id"]), "count": _rng.randi_range(int(amt[0]), int(amt[1]))})
	var valid: Array = []
	for d: Variant in out:
		if ItemRegistry.has_item(String((d as Dictionary)["id"])) and int((d as Dictionary)["count"]) > 0:
			valid.append(d)
	return valid


func _coins(copper: int) -> Array:
	var out: Array = []
	var g: int = copper / 10000
	var s: int = (copper % 10000) / 100
	var c: int = copper % 100
	if g > 0:
		out.append({"id": "gold_coin", "count": g})
	if s > 0:
		out.append({"id": "silver_coin", "count": s})
	if c > 0:
		out.append({"id": "copper_coin", "count": c})
	return out


## Class of the weapon in hand (the guaranteed weapon drop), warrior if none.
func _player_class() -> String:
	var inv: PlayerInventory = inventory()
	if inv != null:
		var slot: Variant = inv.get_hotbar_selected()
		if slot != null:
			var w: Dictionary = WeaponCatalog.get_weapon(String((slot as Dictionary)["item_id"]))
			if not w.is_empty() and String(w.get("class", "")) != "":
				return String(w["class"])
	return "warrior"


func _announce_unlocks(id: String) -> void:
	var u: Dictionary = BossData.get_boss(id).get("unlocks", {})
	var lines: Array = []
	for k: String in ["ore", "area", "ability", "recipes"]:
		var v: String = String(u.get(k, ""))
		if v != "" and not v.begins_with("—"):
			lines.append(v)
	for i in lines.size():
		hud.toast(String(lines[i]), Color(1.0, 0.9, 0.55), 2.0 + i * 1.6)


# ================================================================ ore gate & world hooks

func ore_awake(tile: int) -> bool:
	if not ORE_GATING or not ORE_GATE.has(tile):
		return true
	var id: String = ORE_GATE[tile]
	if is_defeated(id):
		return true
	var key: String = String(((BossData.get_boss(id).get("loot", {}) as Dictionary).get("key", {}) as Dictionary).get("id", ""))
	return key != "" and carrying(key) > 0


func ore_blocked_reason(tile: int) -> String:
	if ore_awake(tile):
		return ""
	return "The vein is asleep. Something below still holds it."


## main.gd calls this when a tile is mined. Returns extra drops [{id, count}]:
## bones and skulls from Stonebeds stone (the Buried King's summon needs them).
func on_tile_broken(cell: Vector3i, tile: int) -> Array:
	var out: Array = []
	var depth: int = Combat.world.get_surface_z(cell.x, 0) - cell.z if Combat.world != null else 0
	var stone: bool = tile in [Constants.T_STONE, Constants.T_DARK_STONE, Constants.T_MOSS_STONE, Constants.T_DEEP_STONE]
	if stone:
		_count("mined_stone")
		if depth >= 10 and depth < 200:
			if _rng.randf() < 0.02:
				out.append({"id": "bone", "count": 1})
			if _rng.randf() < 0.005:
				out.append({"id": "skull", "count": 1})
	elif tile == Constants.T_CRYSTAL_FORMATION or tile == Constants.T_CRYSTAL or tile == Constants.T_CRYSTAL_EXPOSED:
		_count("mined_crystal")
	elif tile == Constants.T_GLOW_MUSHROOM:
		_count("mined_mushroom")
	elif tile == Constants.T_SNOW:
		_count("mined_snow")
	elif tile == Constants.T_SAND:
		_count("mined_sand")
	elif tile == Constants.T_TORCH:
		_count("torches_lost")
	return out


func on_tree_felled() -> void:
	_count("trees")
	if active != null and String(active.get("id")) == "warden" and active.has_method("on_tree_chopped"):
		active.call("on_tree_chopped")


func on_tile_placed(tile: int) -> void:
	if tile == Constants.T_TORCH:
		_count("torches")


func _count(key: String, n: int = 1) -> void:
	counters[key] = int(counters.get(key, 0)) + n
	_mark_dirty()


func _on_enemy_killed(enemy: Node2D, _drops: Array) -> void:
	if enemy is Boss or enemy is BossMinion:
		return
	var d: int = depth_at(enemy.global_position)
	for id: String in NATURAL.keys():
		var band: Array = (NATURAL[id] as Dictionary)["band"]
		if d >= int(band[0]) and d <= int(band[1]):
			_count("kills@" + id)


func _on_player_died() -> void:
	if player_depth() >= 800:
		_count("deaths_deep")


func _on_hit_landed(target: Node2D, info: DamageInfo, _dealt: int) -> void:
	if target != Combat.player_combat or info.source == null or not is_instance_valid(info.source):
		return
	if info.source.has_meta("boss_fx"):
		var b: Variant = info.source.get_meta("boss", null)
		status_apply(String(info.source.get_meta("boss_fx")), b if b is Node and is_instance_valid(b) else null)


# ================================================================ summoning

## Right-click with an item in hand. True = the item was a boss item (handled).
func try_use_item(item_id: String) -> bool:
	if item_id == "altar_of_calling":
		hud.open_altar()
		return true
	var id: String = BossData.boss_for_item(item_id)
	if id == "":
		return false
	var why: String = summon_blocked(id)
	if why != "":
		hud.toast(why, Color(0.85, 0.85, 0.9))
		return true
	var inv: PlayerInventory = inventory()
	if inv != null:
		inv.remove_item(item_id, 1)
	begin_summon(id, "item")
	return true


## "" if this boss can be summoned with its item here and now, else why not.
func summon_blocked(id: String) -> String:
	if active != null or not pending.is_empty():
		return "Something else is already listening."
	var b: Dictionary = BossData.get_boss(id)
	if b.is_empty():
		return "Nothing answers."
	var d: int = player_depth()
	var band: Array = b.get("depth", [-60, 99999])
	if d < int(band[0]) - 10 or d > int(band[1]) + 10:
		var item_name: String = String((b.get("summon", {}) as Dictionary).get("item_name", "It"))
		return "%s stays cold. It wants depth %d–%d (you are at %d)." % [item_name, maxi(int(band[0]), 0), mini(int(band[1]), 1536), d]
	var tm: String = String((b.get("summon", {}) as Dictionary).get("time", "Any"))
	if tm.begins_with("Night") and not is_night():
		return "It will only answer at night. (%s)" % clock_text()
	if tm.begins_with("Day") and is_night():
		return "It will only answer by day. (%s)" % clock_text()
	if tm.begins_with("Midnight") and not (hour() >= 13.0 and hour() < 15.0):
		return "It will only answer at midnight (14:00). (%s)" % clock_text()
	return ""


## Shows the warning line (tier colour, no name), plays the summon sound, and
## the boss rises SUMMON_DELAY seconds later.
func begin_summon(id: String, how: String = "item", at: Vector2 = Vector2.INF) -> void:
	var b: Dictionary = BossData.get_boss(id)
	var s: Dictionary = b.get("summon", {})
	pending = {"id": id, "t": SUMMON_DELAY, "at": at, "how": how}
	hud.warning(String(s.get("warning", "Something stirs...")), tier_color(id))
	var p: Node2D = player()
	if p != null:
		play_sfx(id, "summon_item", p.global_position)
	audio.stinger(String((b.get("music", {}) as Dictionary).get("stinger", "")), -6.0)
	shake(3.0, SUMMON_DELAY)


func _tick_pending(delta: float) -> void:
	if pending.is_empty():
		return
	pending["t"] = float(pending["t"]) - delta
	if float(pending["t"]) > 0.0:
		return
	var id: String = pending["id"]
	var at: Vector2 = pending["at"]
	pending = {}
	if Combat.player_combat == null or bool(Combat.player_combat.get("dead")):
		return
	spawn_boss(id, at)


## Spawns the boss now (no warning). at = Vector2.INF picks a spot near the player.
func spawn_boss(id: String, at: Vector2 = Vector2.INF) -> Boss:
	if active != null and is_instance_valid(active):
		active.queue_free()
	var b: Boss = BossData.create(id)
	var pos: Vector2 = at if at != Vector2.INF else spawn_point(id)
	b.position = pos
	b.home = pos
	Combat.root().add_child(b)
	b.global_position = pos
	active = b
	shake(6.0, 0.8)
	hud.start_fight(b)
	var m: Dictionary = BossData.get_boss(id).get("music", {})
	audio.play_music(String(m.get("file", "")), 1.0)
	b.say.call_deferred("intro")
	boss_started.emit(b)
	return b


## Where a boss appears: flyers above you, swimmers/teleporters level with you,
## The Mouth far to the side, walkers on the floor ~14 tiles away (the side with room).
func spawn_point(id: String) -> Vector2:
	var p: Node2D = player()
	var base: Vector2 = p.global_position if p != null else Vector2.ZERO
	var b: Dictionary = BossData.get_boss(id)
	var method: String = String(b.get("method", "")).to_lower()
	var size: Array = b.get("sprite_size", [96, 96])
	var w: float = float(size[0]) * 0.55
	var h: float = float(size[1]) * 0.85
	var T: float = Combat.TILE
	if id == "the_mouth":
		return base + Vector2(22 * T, 0)
	if "fly" in method or "swim" in method or "teleport" in method or "stationary" in method:
		var best: Vector2 = base + Vector2(10 * T, -5 * T)
		for dx: float in [10.0, -10.0, 7.0, -7.0, 4.0, -4.0]:
			for dy: float in [-5.0, -3.0, -1.0, -7.0]:
				var c: Vector2 = base + Vector2(dx * T, dy * T)
				if not Combat.box_hits(Rect2(c - Vector2(w * 0.5, h), Vector2(w, h))):
					return c
		return best
	for dist: float in [14.0, 10.0, 7.0, 5.0, 18.0, 3.0]:
		for side: float in [1.0, -1.0]:
			var x: float = base.x + side * dist * T
			for k in 15:
				var up: int = (k + 1) / 2 * (1 if k % 2 == 1 else -1)
				var fy: float = floorf(base.y / T) * T - up * T
				var r := Rect2(Vector2(x - w * 0.5, fy - h), Vector2(w, h))
				if not Combat.box_hits(r) and Combat.is_solid_px(Vector2(x, fy + 2.0)):
					return Vector2(x, fy)
	return base + Vector2(6 * T, 0)


# ---------------------------------------------------------------- altar

## Bosses the Altar of Calling can call: every boss you have beaten.
func altar_list() -> Array:
	var out: Array = []
	for id: String in BossData.ids():
		if is_defeated(id):
			out.append(id)
	return out


func altar_cost_text(id: String) -> String:
	var parts: Array = ["%d%% HP" % altar_hp_pct(id)]
	var items: Dictionary = ALTAR_ITEMS.get(id, {})
	for item: String in items.keys():
		var def: ItemDef = ItemRegistry.get_item(item)
		parts.append("%d %s" % [int(items[item]), def.item_name if def != null else item])
	return " + ".join(parts)


func altar_hp_pct(id: String) -> int:
	var txt: String = String((BossData.get_boss(id).get("summon", {}) as Dictionary).get("altar_cost", ""))
	var re := RegEx.create_from_string("(\\d+)% of")
	var m: RegExMatch = re.search(txt)
	return int(m.get_string(1)) if m != null else 30


## "" = called; otherwise why not.
func altar_call(id: String) -> String:
	if not is_defeated(id):
		return "The altar does not know that name yet."
	if altar_day == day and not test_mode:
		return "The altar is still warm. Come back tomorrow."
	if active != null or not pending.is_empty():
		return "Something else is already listening."
	var inv: PlayerInventory = inventory()
	var items: Dictionary = ALTAR_ITEMS.get(id, {})
	for item: String in items.keys():
		if ItemRegistry.has_item(item) and (inv == null or inv.count_item(item) < int(items[item])):
			return "The altar wants %s." % altar_cost_text(id)
	for item: String in items.keys():
		if ItemRegistry.has_item(item) and inv != null:
			inv.remove_item(item, int(items[item]))
	var h: Health = Combat.player_combat.get("health") if Combat.player_combat != null else null
	if h != null:
		h.hp = maxi(h.hp - int(h.hp * altar_hp_pct(id) / 100.0), 1)
	altar_day = day
	_mark_dirty()
	begin_summon(id, "altar")
	return ""


# ---------------------------------------------------------------- natural spawns

func _tick_player_watch(delta: float) -> void:
	var p: Node2D = player()
	if p == null:
		return
	var pp: Vector2 = p.global_position
	var attacking: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if pp.distance_to(_last_ppos) < 2.0 and not attacking:
		_still_t += delta
	else:
		_still_t = 0.0
	_last_ppos = pp
	var r: WorldRenderer = _renderer()
	var lit: float = 1.0
	if r != null:
		var l: Color = r.light_at(floori(pp.x / Combat.TILE), int(roundf(-pp.y / Combat.TILE)) + 1)
		lit = maxf(l.r, maxf(l.g, l.b))
	if lit < 0.08 and player_depth() > 10:
		_dark_t += delta
	else:
		_dark_t = 0.0
	if test_mode:
		return
	_natural_t -= delta
	if _natural_t > 0.0:
		return
	_natural_t = 2.0
	if active != null or not pending.is_empty():
		return
	for id: String in NATURAL.keys():
		if is_defeated(id) or int(natural_day.get(id, -1)) == day:
			continue
		if natural_ready(id):
			natural_day[id] = day
			_mark_dirty()
			begin_summon(id, "natural")
			return


func natural_ready(id: String) -> bool:
	var r: Dictionary = NATURAL.get(id, {})
	if r.is_empty():
		return false
	var d: int = player_depth()
	var band: Array = r["band"]
	if d < int(band[0]) or d > int(band[1]):
		return false
	for k: String in (r.get("need", {}) as Dictionary).keys():
		if int(counters.get(k, 0)) < int(r["need"][k]):
			return false
	for item: String in (r.get("carry", {}) as Dictionary).keys():
		if carrying(item) < int(r["carry"][item]):
			return false
	for b: Variant in r.get("defeated", []):
		if not is_defeated(String(b)):
			return false
	if r.has("still") and _still_t < float(r["still"]):
		return false
	if r.has("dark") and _dark_t < float(r["dark"]):
		return false
	match String(r.get("time", "")):
		"night":
			if not is_night():
				return false
		"dawn":
			if hour() < 18.0:
				return false
		"after_midnight":
			if not (hour() >= 14.0 and hour() < 18.0):
				return false
		"midnight":
			if not (hour() >= 13.5 and hour() < 14.5):
				return false
		"newmoon":
			if not is_new_moon():
				return false
	return true


## Progress toward a natural spawn, for the debug menu: [[label, have, need]].
func natural_progress(id: String) -> Array:
	var r: Dictionary = NATURAL.get(id, {})
	var out: Array = []
	for k: String in (r.get("need", {}) as Dictionary).keys():
		out.append([k, int(counters.get(k, 0)), int(r["need"][k])])
	for item: String in (r.get("carry", {}) as Dictionary).keys():
		out.append(["carry " + item, carrying(item), int(r["carry"][item])])
	return out


# ================================================================ screen

func _tick_shake(delta: float) -> void:
	var p: Node2D = player()
	if p == null or not ("camera" in p):
		return
	var cam: Camera2D = p.get("camera")
	if cam == null:
		return
	if _shake_t > 0.0:
		_shake_t -= delta
		var k: float = _shake * clampf(_shake_t * 2.0, 0.0, 1.0)
		cam.offset = Vector2(_rng.randf_range(-k, k), _rng.randf_range(-k, k))
	else:
		_shake = 0.0
		if cam.offset != Vector2.ZERO:
			cam.offset = Vector2.ZERO


func _tick_screen(st: StatusEffects) -> void:
	var p: Node2D = player()
	var blind: float = 0.0
	var light_k: float = 1.0
	var tint := Color(1, 1, 1, 0)
	var wobble: float = 0.0
	var gray: float = 0.0
	var hide_hud: bool = false
	var muffle: bool = false
	var mute: bool = false
	if st != null:
		blind = st.blind_radius()
		light_k = st.light_mult()
		tint = st.tint()
		wobble = 1.0 if st.rocking() else 0.0
		gray = 0.7 if st.muted() else 0.0
		hide_hud = st.hud_hidden()
		muffle = st.muffled()
		mute = st.muted()
	if _dark_left > 0.0:
		_dark_left -= get_physics_process_delta_time()
		light_k = minf(light_k, 1.0 - _dark_extra * clampf(_dark_left * 2.0, 0.0, 1.0))
	var screen_pos := Vector2(-1, -1)
	if p != null:
		screen_pos = p.get_global_transform_with_canvas().origin + Vector2(0, -13)
	var zoom: float = 1.0
	if p != null and "camera" in p and p.get("camera") != null:
		zoom = (p.get("camera") as Camera2D).zoom.x
	fx.set_state(screen_pos, blind * Combat.TILE * zoom, 1.0 - light_k, tint, wobble, gray)
	audio.set_muffle(muffle, mute)
	if hide_hud != _hud_hidden:
		_hud_hidden = hide_hud
		var scene: Node = main_scene()
		if scene != null:
			for n: String in ["HUD/CombatHUD", "HUD/Hotbar"]:
				var c: CanvasItem = scene.get_node_or_null(n) as CanvasItem
				if c != null:
					c.visible = not hide_hud
		hud.set_status_hidden(hide_hud)


func _show_bubble(boss: Node2D, line: String, col: Color) -> void:
	var key: int = boss.get_instance_id()
	var old: Variant = _bubbles.get(key, null)
	if old != null and is_instance_valid(old):
		(old as Node).queue_free()
	var b := SpeechBubble.new()
	b.target = boss
	b.text = line
	b.color = col
	Combat.root().add_child(b)
	_bubbles[key] = b


func tier_color(id: String) -> Color:
	var s: Dictionary = BossData.get_boss(id).get("summon", {})
	return BossData.color_of(String(s.get("warning_color", "#FFFFFF")))


## The main scene (current_scene in the game; the probes add it under root).
func main_scene() -> Node:
	var scene: Node = get_tree().current_scene
	if (scene == null or not ("world_renderer" in scene)) and Combat.effects_root != null and is_instance_valid(Combat.effects_root):
		scene = Combat.effects_root.get_parent()
	return scene


func _renderer() -> WorldRenderer:
	var scene: Node = main_scene()
	if scene == null or not ("world_renderer" in scene):
		return null
	return scene.get("world_renderer") as WorldRenderer


func _clear_boss_lights() -> void:
	var r: WorldRenderer = _renderer()
	for k: Variant in _lights_used.keys():
		if r != null:
			r.clear_dynamic_light(String(k))
	_lights_used.clear()


# ================================================================ save

func _mark_dirty() -> void:
	if test_mode:
		return
	_save_dirty = true
	_save_t = 3.0


func save() -> void:
	_save_dirty = false
	if test_mode or _seed < 0:
		return
	var f := FileAccess.open(SAVE_FMT % _seed, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"defeated": defeated, "counters": counters, "natural_day": natural_day,
			"altar_day": altar_day, "day": day, "clock": clock}))


func load_progress() -> void:
	reset_progress()
	if test_mode:
		return
	var path: String = SAVE_FMT % _seed
	if not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return
	var dd: Dictionary = d
	defeated = dd.get("defeated", {})
	counters = dd.get("counters", {})
	natural_day = dd.get("natural_day", {})
	altar_day = int(dd.get("altar_day", -99))
	day = int(dd.get("day", 0))
	clock = float(dd.get("clock", 120.0))


func reset_progress() -> void:
	defeated = {}
	counters = {}
	natural_day = {}
	altar_day = -99
	day = 0
	clock = 120.0


## Used by DayNight (sleeping, debug time). Wraps and advances `day` like _tick_clock.
func set_clock(seconds: float) -> void:
	while seconds >= DAY_SECONDS:
		seconds -= DAY_SECONDS
		day += 1
	clock = maxf(seconds, 0.0)
	_mark_dirty()


## Debug / probes.
func debug_defeat_all() -> void:
	for id: String in BossData.ids():
		defeated[id] = maxi(int(defeated.get(id, 0)), 1)
		boss_flag_changed.emit(id)
	_mark_dirty()
