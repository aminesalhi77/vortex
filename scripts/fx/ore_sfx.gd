class_name OreSfx
extends Node

# ============================================================
#	Ore/gem/deposit sound effects (task 14b)
# ============================================================
#	Pooled AudioStreamPlayer2D nodes for hit/break sounds.
#	Maps tile -> sfx group from ore_definitions.json, picks random variant.

const SFX_DIR := "res://assets/audio/sfx/ores/"
const POOL_SIZE := 8			# enough for concurrent mining
const HIT_INTERVAL := 0.15		# seconds between hit sounds while mining

# sfx group -> tile ids (from ore_definitions.json "sfx" field)
var _group_cache: Dictionary = {}
var _hit_cache: Dictionary = {}		# group -> Array[AudioStream]
var _break_cache: Dictionary = {}	# group -> Array[AudioStream]
var _players: Array[AudioStreamPlayer2D] = []
var _next_player: int = 0


func _ready() -> void:
	_load_streams()
	_create_pool()


func _load_streams() -> void:
	# Groups from ore_definitions.json: ore_metal, ore_glow, ore_void, ore_resonant, gem, deposit_soft, ore_soft
	var groups := ["ore_metal", "ore_glow", "ore_void", "ore_resonant", "gem", "deposit_soft", "ore_soft"]
	for g in groups:
		var hits: Array[AudioStream] = []
		var breaks: Array[AudioStream] = []
		for i in range(1, 4):
			var hit_path := SFX_DIR + "%s_hit_%d.wav" % [g, i]
			var break_path := SFX_DIR + "%s_break_%d.wav" % [g, i]
			var hit_stream := load(hit_path)
			var break_stream := load(break_path)
			if hit_stream:
				hits.append(hit_stream)
			if break_stream:
				breaks.append(break_stream)
		_hit_cache[g] = hits
		_break_cache[g] = breaks


func _create_pool() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer2D.new()
		p.name = "OreSfxPlayer_%d" % i
		add_child(p)
		_players.append(p)


func _get_player() -> AudioStreamPlayer2D:
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	return p


# Get sfx group for a tile (from ore_definitions.json "sfx" field).
func _get_group(tile: int) -> String:
	if _group_cache.has(tile):
		return _group_cache[tile]
	# Fallback: infer from tile id ranges
	if tile >= 70 and tile <= 89:
		# Check ore_definitions for this tile's sfx
		# For now use a mapping based on the ore_definitions.json
		# We'll load the JSON once
		var group := _infer_group(tile)
		_group_cache[tile] = group
		return group
	return "ore_soft"  # default


func _infer_group(tile: int) -> String:
	# Mapping from ore_definitions.json sfx field
	match tile:
		70: return "ore_glow"		# meteorite
		71: return "ore_metal"		# mythril
		72: return "ore_metal"		# adamantite
		73: return "ore_void"		# aether
		74: return "deposit_soft"	# fossil
		75: return "deposit_soft"	# salt
		76: return "gem"			# quartz
		77: return "deposit_soft"	# amber
		78: return "ore_resonant"	# resonance
		79: return "ore_metal"		# ghost iron
		80: return "deposit_soft"	# bone block
		81: return "deposit_soft"	# sulfur
		82: return "gem"			# sunstone
		83: return "ore_void"		# voidstone shard
		84: return "gem"			# ruby
		85: return "gem"			# sapphire
		86: return "gem"			# emerald
		87: return "gem"			# topaz
		88: return "ore_void"		# onyx
		89: return "gem"			# moonstone
		# Existing ores
		7, 8, 13, 42, 14, 15, 41, 43, 44, 45, 46: return "ore_metal"  # copper, iron, gold, silver, crystal, obsidian, coal, diamond, sporesteel, emberite, vortexium
		61, 62, 63: return "gem"	# glowing_quartz, amethyst, geode
	return "ore_soft"


# Play a hit sound at world position (called repeatedly while mining).
func play_hit(tile: int, pos: Vector2) -> void:
	var group := _get_group(tile)
	var hits: Array = _hit_cache.get(group, [])
	if hits.is_empty():
		return
	var p := _get_player()
	p.stream = hits[randi() % hits.size()]
	p.position = pos
	p.play()


# Play a break sound at world position (called when tile breaks).
func play_break(tile: int, pos: Vector2) -> void:
	var group := _get_group(tile)
	var breaks: Array = _break_cache.get(group, [])
	if breaks.is_empty():
		return
	var p := _get_player()
	p.stream = breaks[randi() % breaks.size()]
	p.position = pos
	p.play()