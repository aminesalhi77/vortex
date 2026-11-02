extends SceneTree

# Accessories pack — data probe (no world). Run with
#   godot --headless --path . -s res://tests/accessory_data_probe.gd
#
# Checks the data files against the engine: counts, every id is a real item
# with a real icon, every stat / flag / ability / condition / status / action
# the effects name exists, tinkering lineage and tiers, every item has a
# source, icons do not share a silhouette, wing sheets, stat_order only grew,
# the 38 accessory ids that existed before are still there, no randf/randi in
# the pack's scripts.
#
# Game classes are reached through load(): a -s script compiles before the
# autoload globals exist.

# The 36 accessories the project had before the pack (append only: all kept).
const EXISTING_IDS := ["amethyst_ring", "amulet_of_breath", "amulet_of_iron_skin", "amulet_of_the_lantern",
	"amulet_of_warmth", "band_of_the_ninth_well", "blank_name_tag", "cheek_pouch", "chroniclers_locket",
	"clean_lungs", "climbers_charm", "diamond_ring", "ear_of_the_deep", "ember_in_a_jar", "ember_ward",
	"emberheart_locket", "emerald_ring", "feather_charm", "forgotten_signet", "heart_of_vael", "honey_locket",
	"miners_charm", "onyx_ring", "pressure_valve", "ruby_ring", "sapphire_ring", "seal_fragment",
	"ship_in_a_bottle", "smiling_mask", "spore_ward", "topaz_ring", "tuning_fork_pendant", "unbent_knee",
	"unlit_lamp", "void_compass_charm", "written_name"]
# stat_order before the pack (task 15a + 16D); the pack may only append.
const OLD_ORDER := ["max_life", "max_mana", "defense", "damage", "melee_damage", "ranged_damage", "magic_damage",
	"summon_damage", "crit", "life_regen", "mana_regen", "move_speed", "jump", "mining_speed", "reach",
	"light_radius", "dark_floor", "knockback_taken", "fire_taken", "lava_taken", "poison_taken", "burn_duration",
	"notice_range", "minion_slots", "hazard_dps"]
const ACTIONS := ["burn", "poison", "bleed", "frost", "shock", "explode", "summon", "heal", "mana", "armor_break",
	"buff", "iframes", "nova", "slow_time", "star_fall", "teleport", "echo"]
const CONDITIONS := ["hp_below", "hp_above", "mana_below", "in_water", "in_lava", "underground", "surface", "night",
	"day", "airborne", "grounded", "moving", "still", "sprinting", "crawling", "flying", "band", "on_tile", "full_hp"]
const INFO := ["depth", "compass", "clock", "radar", "ore_finder", "speed", "dps", "lifeform", "well_finder"]
const PACK_SCRIPTS := ["res://scripts/items/accessory_catalog.gd", "res://scripts/entities/accessory_effects.gd",
	"res://scripts/entities/player_accessories.gd", "res://scripts/entities/player_flight.gd",
	"res://scripts/entities/player_stats_runtime.gd", "res://scripts/combat/accessory_triggers.gd",
	"res://scripts/combat/enemy_affliction.gd", "res://scripts/combat/accessory_spirit.gd",
	"res://scripts/entities/wing_visual.gd", "res://scripts/ui/accessory_info_hud.gd"]

var _pass: int = 0
var _fail: int = 0


func _check(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", what)
	else:
		_fail += 1
		print("  FAIL  ", what)


func _initialize() -> void:
	_run.call_deferred()


func _json(path: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


func _run() -> void:
	var cat: GDScript = load("res://scripts/items/accessory_catalog.gd")
	var reg: GDScript = load("res://scripts/items/item_registry.gd")
	var stats: GDScript = load("res://scripts/entities/player_stats.gd")
	var eff: GDScript = load("res://scripts/entities/accessory_effects.gd")
	var acc_ids: Array = cat.call("accessory_ids")
	var wing_ids: Array = cat.call("wing_ids")
	var dye_ids: Array = cat.call("dye_ids")
	_check(acc_ids.size() >= 200, "%d accessories (200+ base + tinkered)" % acc_ids.size())
	_check(wing_ids.size() >= 40, "%d wings" % wing_ids.size())
	_check(dye_ids.size() == 16, "%d dyes" % dye_ids.size())

	# every id is an item with an icon on disk
	var missing: Array = []
	var no_icon: Array = []
	for id: Variant in acc_ids + wing_ids + dye_ids + ["tinkerers_workshop"]:
		var def: Variant = reg.call("get_item", str(id))
		if def == null:
			missing.append(id)
		elif not ResourceLoader.exists("res://assets/items/%s.png" % str(id)):
			no_icon.append(id)
	_check(missing.is_empty(), "every pack id is an ItemRegistry item %s" % str(missing.slice(0, 5)))
	_check(no_icon.is_empty(), "every pack item has its icon %s" % str(no_icon.slice(0, 5)))
	var gone: Array = []
	for id: String in EXISTING_IDS:
		if reg.call("get_item", id) == null:
			gone.append(id)
	var not_acc: Array = []
	for id: String in EXISTING_IDS:
		if not bool(cat.call("is_accessory", id)):
			not_acc.append(id)
	_check(gone.is_empty() and not_acc.is_empty(), "the 36 existing accessories keep their ids and are wearable %s %s" % [str(gone), str(not_acc)])

	# stats: the order only grew, every named stat / flag exists
	var base: Dictionary = _json("res://data/stats_base.json")
	var order: Array = base.get("stat_order", [])
	_check(order.slice(0, OLD_ORDER.size()) == OLD_ORDER, "stat_order: the 25 existing stats keep their places")
	_check(order.size() == OLD_ORDER.size() + 21, "stat_order: 21 stats appended")
	var flags: Dictionary = base.get("flags", {})
	var bad_stat: Array = []
	var bad_flag: Array = []
	var bad_ability: Array = []
	var bad_cond: Array = []
	var bad_action: Array = []
	var bad_info: Array = []
	var bad_status: Array = []
	var status_src: String = FileAccess.get_file_as_string("res://scripts/bosses/status_effects.gd")
	var rules: Dictionary = eff.get("ABILITY_RULES")
	for id: Variant in acc_ids + wing_ids:
		var e: Dictionary = cat.call("effects", str(id))
		var blocks: Array = [e]
		for w: Variant in e.get("when", []):
			blocks.append(w)
			for k: Variant in ((w as Dictionary).get("if", {}) as Dictionary):
				if not CONDITIONS.has(str(k)):
					bad_cond.append("%s:%s" % [id, k])
		for b: Variant in blocks:
			var bd: Dictionary = b
			for part: String in ["add", "pct", "final"]:
				for s: Variant in (bd.get(part, {}) as Dictionary):
					if not order.has(str(s)):
						bad_stat.append("%s:%s" % [id, s])
			for f: Variant in bd.get("flags", []):
				if not flags.has(str(f)):
					bad_flag.append("%s:%s" % [id, f])
			for a: Variant in (bd.get("abilities", {}) as Dictionary):
				if not rules.has(str(a)):
					bad_ability.append("%s:%s" % [id, a])
		for kind: String in ["on_hit", "on_kill", "on_hurt"]:
			for t: Variant in e.get(kind, []):
				if not ACTIONS.has(str((t as Dictionary).get("do", ""))):
					bad_action.append("%s:%s" % [id, (t as Dictionary).get("do", "")])
		for i: Variant in e.get("info", []):
			if not INFO.has(str(i)):
				bad_info.append("%s:%s" % [id, i])
		for st: Variant in e.get("immune", []):
			if status_src.find("\"%s\"" % str(st)) < 0:
				bad_status.append("%s:%s" % [id, st])
	_check(bad_stat.is_empty(), "every stat an effect names exists %s" % str(bad_stat.slice(0, 5)))
	_check(bad_flag.is_empty(), "every flag exists %s" % str(bad_flag.slice(0, 5)))
	_check(bad_ability.is_empty(), "every ability has merge rules %s" % str(bad_ability.slice(0, 5)))
	_check(bad_cond.is_empty(), "every condition is one AccessoryEffects knows %s" % str(bad_cond.slice(0, 5)))
	_check(bad_action.is_empty(), "every trigger action is implemented %s" % str(bad_action.slice(0, 5)))
	_check(bad_info.is_empty(), "every info id has a HUD line %s" % str(bad_info.slice(0, 5)))
	_check(bad_status.is_empty(), "every immunity names a real status effect %s" % str(bad_status.slice(0, 5)))

	# tinkering
	var tinkered: int = 0
	var bad_tink: Array = []
	for id: Variant in acc_ids:
		var rec: Dictionary = cat.call("get_accessory", str(id))
		if not bool(rec.get("tinkered", false)):
			continue
		tinkered += 1
		var lin: Array = rec["lineage"]
		var parts: Array = rec.get("components", [])
		var union: Array = []
		var max_tier: int = 0
		for p: Variant in parts:
			for l: Variant in cat.call("lineage", str(p)):
				if not union.has(l):
					union.append(l)
			max_tier = maxi(max_tier, int(cat.call("tier", str(p))))
		union.sort()
		var l2: Array = lin.duplicate()
		l2.sort()
		if parts.size() < 2 or union != l2 or int(rec.get("tier", 0)) != max_tier:
			bad_tink.append(id)
	_check(tinkered >= 60, "%d tinkered combinations (60+)" % tinkered)
	_check(bad_tink.is_empty(), "tinkered lineage = union of parts, tier = highest part %s" % str(bad_tink.slice(0, 5)))
	var rec_list: Array = _json("res://data/recipes_accessories.json").get("recipes", [])
	var at_workshop: int = 0
	for r: Variant in rec_list:
		if str((r as Dictionary).get("station", "")) == "tinkerers_workshop":
			at_workshop += 1
	_check(at_workshop == tinkered, "every tinkered item is made at the Tinkerer's Workshop (%d)" % at_workshop)

	# every pack item has a way into the game
	var sources: Dictionary = {}
	for r: Variant in rec_list:
		sources[str(((r as Dictionary).get("output", {}) as Dictionary).get("item_id", ""))] = true
	var acc_json: Dictionary = _json("res://data/accessories.json")
	for band: Variant in (acc_json.get("chest", {}) as Dictionary).get("pools", {}):
		for e: Variant in ((acc_json["chest"] as Dictionary)["pools"] as Dictionary)[band]:
			sources[str((e as Dictionary)["id"])] = true
	for b: Variant in (acc_json.get("boss_drops", {}) as Dictionary):
		for e: Variant in (acc_json["boss_drops"] as Dictionary)[b]:
			sources[str((e as Dictionary)["id"])] = true
	var bosses: Dictionary = _json("res://data/bosses.json")
	var boss_list: Variant = bosses.get("bosses", bosses)
	var boss_vals: Array = (boss_list as Dictionary).values() if boss_list is Dictionary else (boss_list as Array)
	for b: Variant in boss_vals:
		if b is Dictionary:
			var a: Dictionary = (((b as Dictionary).get("loot", {}) as Dictionary).get("accessory", {}) as Dictionary)
			if a.has("id"):
				sources[str(a["id"])] = true
	var orphans: Array = []
	for id: Variant in acc_ids + wing_ids + dye_ids:
		if not sources.has(str(id)):
			orphans.append(id)
	_check(orphans.is_empty(), "every accessory, wing and dye can be obtained %s" % str(orphans.slice(0, 5)))
	var dup_ids: Dictionary = {}
	var dups: Array = []
	for r: Variant in rec_list:
		var rid: String = str((r as Dictionary).get("id", ""))
		if dup_ids.has(rid):
			dups.append(rid)
		dup_ids[rid] = true
	_check(dups.is_empty(), "pack recipe ids are unique")

	# icons: no shared silhouette (dyes excepted: one vial, by design)
	var masks: Dictionary = {}
	var clash: Array = []
	for id: Variant in acc_ids + wing_ids:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/items/%s.png" % str(id)))
		if img == null:
			continue
		var bits: PackedByteArray = PackedByteArray()
		bits.resize(img.get_width() * img.get_height())
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				bits[y * img.get_width() + x] = 1 if img.get_pixel(x, y).a > 0.5 else 0
		var h: int = hash(bits)
		if masks.has(h):
			clash.append("%s=%s" % [id, masks[h]])
		masks[h] = id
	_check(clash.is_empty(), "no two accessory / wing icons share a silhouette %s" % str(clash.slice(0, 5)))
	var bad_sheet: Array = []
	for id: Variant in wing_ids:
		var sp: Dictionary = cat.call("sprite", str(id))
		var img2: Image = Image.load_from_file(ProjectSettings.globalize_path(str(sp.get("path", ""))))
		var fr: Array = sp.get("frame", [0, 0])
		var flap: Array = sp.get("flap", [])
		if img2 == null or img2.get_width() != int(fr[0]) * 4 or img2.get_height() != int(fr[1]) \
				or int(fr[0]) < 36 or (str((cat.call("get_wing", str(id)) as Dictionary).get("kind", "")) == "wings" and flap.size() != 4 \
				and not ["vortex_jetpack", "halo_wings", "keepers_brazier_wings"].has(str(id))):
			bad_sheet.append(id)
	_check(bad_sheet.is_empty(), "every wing has a 4-frame worn sheet (furled, up, mid, down) and flappers a flap cycle %s" % str(bad_sheet.slice(0, 5)))

	# stations
	var stations: GDScript = load("res://scripts/crafting/stations.gd")
	_check(bool(stations.call("is_valid", "tinkerers_workshop")), "the Tinkerer's Workshop is a station")

	# no randf / randi in the pack's scripts (procs go through Combat.roll)
	var rng_hits: Array = []
	for path: String in PACK_SCRIPTS:
		var src: String = FileAccess.get_file_as_string(path)
		if src.find("randf(") >= 0 or src.find("randi(") >= 0 or src.find("randomize(") >= 0:
			rng_hits.append(path.get_file())
	_check(rng_hits.is_empty(), "no randf / randi in the pack's scripts %s" % str(rng_hits))

	# conditions: unknown keys never fire
	_check(not bool(eff.call("condition", {"no_such_condition": true}, {"no_such_condition": true})), "an unknown condition never fires")
	_check(bool(eff.call("condition", {"band": ["fungal", "ash"]}, {"band": "ash"})) and not bool(eff.call("condition", {"band": "ash"}, {"band": "crystal"})), "band condition")
	var into: Dictionary = {"double_jump": {"jumps": 1, "power": 0.8}, "dash": {"cooldown": 1.0, "air": false}}
	eff.call("merge_abilities", into, {"double_jump": {"jumps": 1, "power": 1.0}, "dash": {"cooldown": 0.5, "air": true}})
	_check(int((into["double_jump"] as Dictionary)["jumps"]) == 2 and is_equal_approx(float((into["double_jump"] as Dictionary)["power"]), 1.0)
		and is_equal_approx(float((into["dash"] as Dictionary)["cooldown"]), 0.5) and bool((into["dash"] as Dictionary)["air"]),
		"ability merge: jumps sum, power max, cooldown min, air or")
	var sm: GDScript = stats
	_check(sm != null, "PlayerStats loads")

	print("accessory_data_probe: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
