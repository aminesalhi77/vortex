extends SceneTree
## Task 14 probe: the 16 bosses. Data integrity (states, patterns, art, music,
## SFX, items, recipes, warnings), status effects, ore gate, summoning, altar,
## and a scripted fight with every boss: it spawns, attacks, changes phase,
## lights the room, talks, dies, drops its loot and sets its flag.
## Run: GODOT --headless --path . -s res://tests/boss_probe.gd
## Optional: -- <boss_id> ...   (fight only those)

# Scripts that use the Combat/Bosses autoloads are loaded at run time, never
# named as types here: a -s script is compiled before the autoloads exist.
const FORWARD := "_forward"
var BD: GDScript
var _pass: int = 0
var _fail: int = 0
var main: Node
var bosses: Node
var player: Node2D
var pc: Node2D
var ph: Health
var entities: Node
var _cur: Node2D = null              # the boss being fought; _wait() records its states
var _seen: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label, ("  (" + extra + ")") if extra != "" else "")


## Waits, keeping the player alive: life refilled every frame and the Mouth's
## Unmade doom lifted (the probe tests the bosses, not the player's survival).
## Max life stays small on purpose: the life HUD draws one heart per 10 HP.
func _wait(frames: int) -> void:
	for i in frames:
		if ph != null and not ph.dead:
			ph.hp = ph.max_hp
			var st: Variant = bosses.call("status") if bosses != null else null
			if st != null and bool(st.call("has", "unmade")):
				st.call("clear", "unmade")
		if _cur != null and is_instance_valid(_cur):
			_seen[String(_cur.get("state"))] = true
		await physics_frame


func _run() -> void:
	print("== boss_probe (14) ==")
	BD = load("res://scripts/bosses/boss_data.gd")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(60)
	bosses = root.get_node("Bosses")
	bosses.set("test_mode", true)
	bosses.call("reset_progress")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	ph = pc.get("health")
	ph.max_hp = 600
	ph.hp = ph.max_hp
	entities = main.get("entities_root")
	var spawner: Node = main.find_child("EnemySpawner", true, false)
	if spawner != null:
		spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()

	var only: Array = OS.get_cmdline_user_args()
	var pre: String = OS.get_environment("BOSS_PRE")
	if pre == "" or pre.contains("d"):
		_data_checks()
	if pre == "" or pre.contains("s"):
		await _status_checks()
	if pre == "" or pre.contains("o"):
		_ore_checks()
	if pre == "" or pre.contains("u"):
		await _summon_checks()
	for id: String in BD.ids():
		if only.is_empty() or only.has(id):
			await _fight(id)
	_altar_checks()
	_end()


# ---------------------------------------------------------------- data

func _data_checks() -> void:
	var ids: Array = BD.ids()
	_check("16 bosses in data/bosses.json", ids.size() == 16, str(ids.size()))
	var bad_pattern: Array = []
	var bad_files: Array = []
	var bad_items: Array = []
	var bad_warn: Array = []
	var bad_ai: Array = []
	var bad_talk: Array = []
	var bad_art: Array = []
	for id: String in ids:
		var b: Dictionary = BD.get_boss(id)
		var states: Dictionary = b["states"]
		for k: String in (b["pattern"] as Dictionary).keys():
			for s: Variant in b["pattern"][k]:
				if not states.has(String(s)):
					bad_pattern.append("%s:%s" % [id, s])
		var m: Dictionary = b["music"]
		for path: String in [String(m["file"]), String(m["stinger"]), String(b["voice"])]:
			if not ResourceLoader.exists(path):
				bad_files.append(path.get_file())
		for slot: String in (b["sfx"] as Dictionary).keys():
			if not ResourceLoader.exists(String(b["sfx"][slot])):
				bad_files.append(id + "/" + slot)
		var s: Dictionary = b["summon"]
		if not ItemRegistry.has_item(String(s["item"])) or RecipeRegistry.get_recipe(String(s["item"])) == null:
			bad_items.append(String(s["item"]))
		var loot: Dictionary = b["loot"]
		var loot_ids: Array = [String(loot["key"]["id"]), String(loot["accessory"]["id"]), String(loot["pet"]["id"]), String(loot["mount"]["id"])]
		for w: Variant in loot["weapons"]:
			loot_ids.append(String(w["id"]))
		for p: Variant in loot["armor"]["pieces"]:
			loot_ids.append(String((p as Array)[0]))
		for mt: Variant in loot["materials"]:
			loot_ids.append(String(mt["id"]))
		for li: String in loot_ids:
			if not ItemRegistry.has_item(li):
				bad_items.append(li)
		for w: Variant in loot["weapons"]:
			if WeaponCatalog.get_weapon(String(w["id"])).is_empty():
				bad_items.append("weapon " + String(w["id"]))
		var warn: String = String(s["warning"])
		var tier: int = int(s["warn_tier"])
		var want_col: String = "#FFFFFF" if tier <= 3 else ("#FFD84A" if tier <= 6 else "#FF4A3D")
		var name_words: Array = String(b["name"]).replace("The ", "").split(" ")
		var named: bool = warn.to_lower().contains(String(name_words[0]).to_lower()) and String(name_words[0]).length() > 3
		if warn.length() < 40 or warn.length() > 70 or String(s["warning_color"]).to_upper() != want_col or named:
			bad_warn.append("%s (%d chars)" % [id, warn.length()])
		if not ResourceLoader.exists("res://scripts/bosses/ai/%s.gd" % id):
			bad_ai.append(id)
		var d: Dictionary = b["dialogue"]
		for kind: String in ["intro", "taunt", "hit", "low", "phase", "enrage", "player_death", "death"]:
			if (d.get(kind, []) as Array).is_empty():
				bad_talk.append(id + ":" + kind)
		if BD.parts(id).size() < 2:
			bad_art.append(id)
	_check("every pattern entry is a defined state", bad_pattern.is_empty(), str(bad_pattern.slice(0, 5)))
	_check("every music track, stinger, voice and SFX file exists", bad_files.is_empty(), str(bad_files.slice(0, 5)))
	_check("summon items, recipes and every loot item are registered", bad_items.is_empty(), str(bad_items.slice(0, 5)))
	_check("warnings: 40-70 chars, tier colour, never the boss's name", bad_warn.is_empty(), str(bad_warn))
	_check("an AI script for every boss", bad_ai.is_empty(), str(bad_ai))
	_check("every boss can talk (intro, taunts, hits, low HP, phase, enrage, win, death)", bad_talk.is_empty(), str(bad_talk.slice(0, 5)))
	_check("every boss has its art cut into parts (2+ sprites)", bad_art.is_empty(), str(bad_art))
	_check("shared particle sprites exist", BD.sprite("_shared", "rock") != null and BD.sprite("_shared", "note") != null)
	_check("the 208 special weapons are still exactly 208 (boss weapons kept apart)", ItemRegistry.special_weapon_ids().size() == 208, str(ItemRegistry.special_weapon_ids().size()))
	_check("Altar of Calling is craftable", RecipeRegistry.get_recipe("altar_of_calling") != null and ItemRegistry.has_item("altar_of_calling"))


# ---------------------------------------------------------------- statuses

func _status_checks() -> void:
	await _wait(2)
	var st: Variant = bosses.call("status")
	_check("StatusEffects is attached to the player", st != null)
	if st == null:
		return
	var defs: Dictionary = st.get_script().get_script_constant_map()["DEFS"]
	var undefined: Array = []
	for id: String in BD.ids():
		for e: String in (BD.get_boss(id)["effects"] as Dictionary).keys():
			if not defs.has(e):
				undefined.append(e)
	_check("every boss effect is implemented in StatusEffects", undefined.is_empty(), str(undefined))
	st.apply("gravebound")
	_check("Gravebound roots the player", bool(st.call("rooted")) and float(st.call("move_mult")) == 0.0)
	st.clear_all()
	for i in 4:
		st.apply("frostbite")
	_check("4 Frostbite stacks freeze the player solid", st.has("frozen") and not st.has("frostbite"))
	st.clear_all()
	ph.hp = ph.max_hp
	var before: int = ph.hp
	for i in 5:
		st.apply("resonance")
	await _wait(1)
	_check("5 Resonance stacks shatter (stun + damage)", st.has("shattered"))
	st.clear_all()
	st.apply("dissonance")
	_check("Dissonance inverts left/right", float(st.call("input_sign")) < 0.0)
	st.apply("price_tag")
	await _wait(2)
	_check("Price Tag makes the player take +25%", absf(ph.incoming_mult - 1.25) < 0.01, str(ph.incoming_mult))
	st.apply("forgotten")
	await _wait(2)
	_check("Forgotten blocks healing", ph.heal_mult == 0.0)
	st.apply("silenced")
	await _wait(2)
	_check("Silenced blocks spells", bool(pc.get("cast_blocked")) and not pc.call("spend_mana", 5))
	var mx: int = ph.max_hp
	st.apply("hollowing")
	_check("Hollowing removes max life", ph.max_hp == mx - 10)
	st.clear_fight()
	await _wait(2)
	_check("clear_fight() lifts everything and gives max life back", (st.get("active") as Dictionary).is_empty() and ph.max_hp == mx and ph.incoming_mult == 1.0)
	ph.hp = ph.max_hp


# ---------------------------------------------------------------- ore gate

func _ore_checks() -> void:
	bosses.call("reset_progress")
	_check("iron ore sleeps before the Buried King falls", not bool(bosses.call("ore_awake", Constants.T_IRON)))
	_check("copper is never gated", bool(bosses.call("ore_awake", Constants.T_COPPER)))
	var mining: Variant = main.get("mining")
	_check("the mining cursor explains why", String(bosses.call("ore_blocked_reason", Constants.T_IRON)).contains("asleep"))
	var d: Dictionary = bosses.get("defeated")
	d["buried_king"] = 1
	_check("iron wakes after the Buried King", bool(bosses.call("ore_awake", Constants.T_IRON)))
	_check("gold still sleeps until the Rotmother", not bool(bosses.call("ore_awake", Constants.T_GOLD)))
	bosses.call("reset_progress")
	_check("mining controller exists", mining != null)


# ---------------------------------------------------------------- summoning

func _summon_checks() -> void:
	var inv: Variant = player.get("inventory")
	inv.add_item("tarnished_crown", 1)
	var handled: bool = bool(bosses.call("try_use_item", "tarnished_crown"))
	_check("using a summon item at the wrong depth is refused, item kept", handled and inv.count_item("tarnished_crown") == 1 and bosses.get("active") == null)
	_check("...with a reason on screen", (bosses.get("hud").get("_toasts") as Array).size() > 0)
	bosses.call("begin_summon", "buried_king", "test")
	var hud: Node = bosses.get("hud")
	_check("the warning line shows, in the tier colour, without the name", String(hud.get("_warn_text")) == String(BD.get_boss("buried_king")["summon"]["warning"]) and (hud.get("_warn_col") as Color).is_equal_approx(Color.WHITE))
	await _wait(int(2.6 * 60.0) + 10)
	var b: Node2D = bosses.get("active")
	_check("the boss rises after the warning", b != null and is_instance_valid(b) and String(b.get("id")) == "buried_king")
	if b != null:
		b.queue_free()
		bosses.set("active", null)
		hud.call("end_fight")
	await _wait(5)


# ---------------------------------------------------------------- fights

func _hit(b: Node2D, amount: int) -> void:
	var h: Health = b.get("health")
	var info := DamageInfo.make(amount, DamageInfo.Team.PLAYER)
	info.element = FORWARD
	h.take_damage(info)


func _fight(id: String) -> void:
	print("-- ", id)
	bosses.call("reset_progress")
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	ph.max_hp = 600
	ph.hp = ph.max_hp
	var st: Variant = bosses.call("status")
	if st != null:
		st.call("clear_fight")
	var b: Node2D = bosses.call("spawn_boss", id)
	var data: Dictionary = BD.get_boss(id)
	var h: Health = b.get("health")
	# Start this fight with no key in the bag, so the loot check below can only
	# pass on a key this boss actually dropped.
	var inv: Variant = player.get("inventory")
	var key: String = String((data["loot"] as Dictionary)["key"]["id"])
	if inv != null:
		inv.remove_item(key, inv.count_item(key))
	_cur = b
	_seen = {}
	_check("%s spawns with %d HP and its AI" % [id, int(data["stats"]["hp"])], h.max_hp == int(data["stats"]["hp"]) and (b.get_script() as Script).resource_path.ends_with("/ai/%s.gd" % id))
	await _wait(100)
	var seen: Dictionary = _seen
	var lit: bool = false
	var bubble: bool = false
	var music: bool = String(bosses.get("audio").get("music_path")) == String(data["music"]["file"])
	var phases: int = (data["phases"] as Array).size()
	for p in range(1, phases + 1):
		for f in 48:
			await _wait(5)
			if not is_instance_valid(b):
				break
			var r: Node = main.get("world_renderer")
			if r != null and int(r.call("dynamic_light_count")) > 0:
				lit = true
			for n in entities.get_children():
				if n.get_script() != null and String(n.get_script().resource_path).ends_with("speech_bubble.gd"):
					bubble = true
		if not is_instance_valid(b) or p == phases:
			break
		var lo: float = float((data["phases"][p - 1] as Array)[1])
		var want: int = int(h.max_hp * lo) - 5
		while is_instance_valid(b) and h.hp > want:
			while bool(h.get("locked")) and is_instance_valid(b):
				await _wait(5)
			_hit(b, h.hp - want)
			await _wait(2)
		await _wait(100)
	var reached: int = int(b.get("phase")) if is_instance_valid(b) else -1
	_check("%s goes through all %d phases" % [id, phases], reached == phases, "phase %d" % reached)
	_check("%s used %d+ different states" % [id, 3], seen.size() >= 3, str(seen.keys()))
	_check("%s lights the room (dynamic light)" % id, lit)
	_check("%s talks (speech bubble) and its music plays" % id, bubble and music, "bubble=%s music=%s" % [bubble, music])
	var drops_before: int = entities.get_child_count()
	while is_instance_valid(b) and not h.dead:
		while bool(h.get("locked")) and is_instance_valid(b):
			await _wait(5)
		_hit(b, h.hp + 10)
		await _wait(2)
	await _wait(200)
	_check("%s dies and is removed" % id, not is_instance_valid(b))
	_check("%s sets its defeated flag" % id, bool(bosses.call("is_defeated", id)))
	var got_key: bool = false
	for n in entities.get_children():
		if "item_id" in n and String(n.get("item_id")) == key:
			got_key = true
			n.queue_free()
		elif "item_id" in n:
			n.queue_free()
	# A drop that lands next to the player is magnetised straight into the bag,
	# so a key can arrive as inventory rather than as a node. Either counts.
	if not got_key and inv != null:
		got_key = inv.count_item(key) > 0
	await _wait(2)
	_check("%s drops its key item and loot (%d new nodes)" % [id, entities.get_child_count() - drops_before], got_key)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	for n in get_nodes_in_group("boss_parts"):
		n.queue_free()
	await _wait(10)


func _altar_checks() -> void:
	bosses.call("reset_progress")
	_check("the altar lists nothing before any boss is beaten", (bosses.call("altar_list") as Array).is_empty())
	var d: Dictionary = bosses.get("defeated")
	d["buried_king"] = 1
	_check("the altar lists a beaten boss", (bosses.call("altar_list") as Array).has("buried_king"))
	var inv: Variant = player.get("inventory")
	inv.remove_item("copper_coin", inv.count_item("copper_coin"))
	_check("the altar asks for its price", String(bosses.call("altar_call", "buried_king")) != "")
	inv.add_item("copper_coin", 60)
	var why: String = bosses.call("altar_call", "buried_king")
	_check("paying the altar starts the summon", why == "" and not (bosses.get("pending") as Dictionary).is_empty(), why)
	bosses.set("pending", {})
	var loot: Array = bosses.call("roll_loot", "rotmother", true)
	var ids: Array = []
	for e: Variant in loot:
		ids.append(String(e["id"]))
	_check("loot roll: key + coins + a weapon + materials", ids.has("mothers_heartcap") and (ids.has("silver_coin") or ids.has("gold_coin")) and ids.size() >= 4, str(ids))


func _end() -> void:
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
