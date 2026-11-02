class_name AccessoryInfoHUD
extends Control

# ============================================================
#	AccessoryInfoHUD — the informational accessories
# ============================================================
# Right edge, under the life and mana icons; one line per "info" id that a worn
# accessory lists (PlayerAccessories.info()). Hidden while the inventory sheet
# is open (main.gd), like the rest of the corner HUD. Refreshes 4 times a second.
#
#   depth        tiles below the surface and the band name
#   compass      tiles east / west of the world's centre column
#   clock        Bosses.clock_text()
#   radar        hostile creatures within RADAR_TILES
#   ore_finder   the hardest ore within ORE_TILES (OreConfig.is_ore_gem, Constants.MIN_TIER)
#   speed        current speed in tiles per second
#   dps          damage the player dealt over the last DPS_WINDOW seconds
#   lifeform     the toughest creature within RADAR_TILES
#   well_finder  direction and distance to the nearest Well (cave plan)

const RADAR_TILES := 50.0
const ORE_TILES := 18
const DPS_WINDOW := 3.0
const TOP := 112.0
const LINE_H := 18.0
const FONT := 13

var player: Node2D = null
var world: WorldData = null
var _labels: Array[Label] = []
var _hits: Array = []        # [time, damage]
var _clock: float = 0.0
var _acc: float = 0.0


func _init() -> void:
	name = "AccessoryInfoHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -260.0
	offset_right = -20.0
	offset_top = TOP
	offset_bottom = TOP + LINE_H * 9.0


func setup(p: Node2D, w: WorldData) -> void:
	player = p
	world = w
	var combat: Node = get_node_or_null("/root/Combat")
	if combat != null:
		combat.connect("hit_landed", _on_hit)


func _on_hit(target: Node2D, info: DamageInfo, dealt: int) -> void:
	if info.team != DamageInfo.Team.PLAYER or target == Combat.player_combat:
		return
	_hits.append([_clock, dealt])


func _process(delta: float) -> void:
	_clock += delta
	_acc += delta
	if _acc < 0.25:
		return
	_acc = 0.0
	refresh()


func lines() -> Array[String]:
	var out: Array[String] = []
	if player == null:
		return out
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc == null:
		return out
	for id: Variant in acc.call("info"):
		var s: String = line_for(str(id))
		if not s.is_empty():
			out.append(s)
	return out


func refresh() -> void:
	var ls: Array[String] = lines()
	while _labels.size() < ls.size():
		var l := UITheme.make_label("", FONT, UITheme.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size = Vector2(240.0, LINE_H)
		l.position = Vector2(0.0, float(_labels.size()) * LINE_H)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_labels.append(l)
	for i in range(_labels.size()):
		_labels[i].visible = i < ls.size()
		if i < ls.size():
			_labels[i].text = ls[i]


func line_for(id: String) -> String:
	var rt: Node = player.get_node_or_null("StatsRuntime")
	match id:
		"depth":
			var d: int = int(rt.call("depth_tiles")) if rt != null else 0
			if d <= 0:
				return "Surface (%d up)" % -d
			return "Depth %d  (%s)" % [d, AccessoryCatalog.band_for_depth(float(d)).capitalize()]
		"compass":
			if world == null:
				return ""
			var x: int = int(floor(player.position.x / float(Constants.TILE_W))) - int(world.width * 0.5)
			return "Centre" if x == 0 else "%d %s" % [absi(x), "east" if x > 0 else "west"]
		"clock":
			var b: Node = get_node_or_null("/root/Bosses")
			return str(b.call("clock_text")) if b != null else ""
		"radar":
			return "%d creatures nearby" % _nearby().size()
		"lifeform":
			var best: Node2D = null
			var best_hp: int = -1
			for e: Node2D in _nearby():
				var h: Variant = e.get("health")
				var hp: int = (h as Health).max_hp if h is Health else 0
				if hp > best_hp:
					best_hp = hp
					best = e
			if best == null:
				return "No creatures nearby"
			var nm: Variant = best.get("display_name")
			return "Toughest: %s" % (str(nm) if nm != null else str(best.name).capitalize())
		"speed":
			var v: Variant = player.get("velocity")
			var sp: float = (v as Vector2).length() if v is Vector2 else 0.0
			return "Speed %.1f tiles/s" % (sp / float(Constants.TILE_W))
		"dps":
			var total: int = 0
			var keep: Array = []
			for h: Variant in _hits:
				if _clock - float((h as Array)[0]) <= DPS_WINDOW:
					keep.append(h)
					total += int((h as Array)[1])
			_hits = keep
			return "%d damage per second" % int(round(float(total) / DPS_WINDOW))
		"ore_finder":
			return _ore_line()
		"well_finder":
			return _well_line()
	return ""


func _nearby() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		var n: Node2D = e as Node2D
		if n != null and n.global_position.distance_to(player.global_position) <= RADAR_TILES * float(Constants.TILE_W):
			out.append(n)
	return out


func _ore_line() -> String:
	if world == null:
		return ""
	var cx: int = int(floor(player.position.x / float(Constants.TILE_W)))
	var cz: int = int(player.get("current_z"))
	var best: int = -1
	var best_v: float = -1.0
	for dz in range(-ORE_TILES, ORE_TILES + 1):
		for dx in range(-ORE_TILES, ORE_TILES + 1):
			var t: int = world.get_tile(cx + dx, 0, cz + dz)
			if OreConfig.is_ore_gem(t):
				# rank by the pickaxe tier the ore needs, then by id
				var v: float = float(Constants.MIN_TIER.get(t, 0)) * 1000.0 + float(t)
				if v > best_v:
					best_v = v
					best = t
	if best < 0:
		return "No ore nearby"
	return "%s nearby" % Constants.tile_name(best)


func _well_line() -> String:
	if world == null or world.grid == null:
		return ""
	var plan: Variant = world.grid.plans.get("cave_plan", {})
	var wells: Array = (plan as Dictionary).get("wells", []) if plan is Dictionary else []
	if wells.is_empty():
		return "No Wells known"
	var px: float = player.position.x / float(Constants.TILE_W)
	var best: float = INF
	for w: Variant in wells:
		var wx: float = float((w as Array)[0])
		if absf(wx - px) < absf(best):
			best = wx - px
	return "Well %d %s" % [int(absf(best)), "east" if best > 0.0 else "west"]
