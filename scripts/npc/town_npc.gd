class_name TownNPC
extends Node2D

## TownNPC — a townsfolk that walks on CharacterRig, wanders, goes home at night, and talks.

const CHARACTER_RIG_SCENE := "res://scripts/entities/character_rig.gd"
const SPEECH_BUBBLE_SCENE := "res://scripts/bosses/speech_bubble.gd"

var npc_id: String = ""
var def: Dictionary = {}
var rig: CharacterRig = null
var bubble: SpeechBubble = null

var state: String = "idle"        # idle | wander | home | talking | homeless
var state_timer: float = 0.0
var home_pos: Vector2 = Vector2.ZERO
var wander_target: Vector2 = Vector2.ZERO
var speed: float = 40.0
var velocity: Vector2 = Vector2.ZERO

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_speech: float = 0.0

func _init() -> void:
	name = "TownNPC"

func _ready() -> void:
	add_to_group("town_npcs")

	# Build CharacterRig child
	rig = CharacterRig.new()
	rig.name = "CharacterRig"
	add_child(rig)
	if def.has("character"):
		rig.set_character(def.character)
	set_scale(Vector2(2.0 / 3.0, 2.0 / 3.0))

	# Speech bubble
	bubble = SpeechBubble.new()
	bubble.name = "SpeechBubble"
	add_child(bubble)

	_rng.randomize()
	_rng.seed = npc_id.hash() ^ Time.get_ticks_msec()

	_enter_state("idle")

func _process(delta: float) -> void:
	var p: Node2D = null
	if Bosses != null:
		p = Bosses.player()
	if p == null:
		return
	if state == "talking":
		return
	state_timer -= delta

	# Update home position from Town
	var town_data: Dictionary = Town.get_npc(npc_id) if Town != null else {}
	if town_data.has("house") and town_data["house"] != null:
		var h: Vector2i = town_data["house"]
		home_pos = Vector2(float(h.x), float(h.y)) * float(Constants.TILE_W) + Vector2(0.0, -16.0)

	# Night behavior
	var is_night: bool = DayNight != null and DayNight.is_night()
	is_night = is_night or (Bosses != null and Bosses.is_night())
	if is_night and state != "home":
		_enter_state("home")
	elif not is_night and state == "home":
		_enter_state("idle")

	# State machine
	match state:
		"idle":
			if state_timer <= 0.0:
				var walk_chance := _rng.randf_range(0.3, 0.7)
				if walk_chance > 0.5:
					_enter_state("wander")
				else:
					_enter_state("idle")
		"wander":
			if state_timer <= 0.0:
				_enter_state("idle")
			else:
				_walk_toward(wander_target, delta)
		"home":
			_walk_toward(home_pos, delta)
		"homeless":
			_walk_toward(Vector2.ZERO, delta)

	# Face movement direction
	if rig != null and velocity.x != 0.0:
		rig.set_facing(velocity.x > 0.0)

	# Ambient speech bubbles
	var dist_to_player: float = global_position.distance_to(p.global_position)
	if dist_to_player < 120.0 and Time.get_ticks_msec() / 1000.0 - _last_speech > 25.0:
		if _rng.randf() < 0.02:
			_say_ambient()

func _enter_state(new_state: String) -> void:
	state = new_state
	state_timer = 0.0
	velocity = Vector2.ZERO
	match new_state:
		"idle":
			state_timer = _rng.randf_range(2.0, 6.0)
		"wander":
			state_timer = _rng.randf_range(2.0, 8.0)
			wander_target = _pick_wander_target()
		"home":
			state_timer = 999.0
		"homeless":
			state_timer = 999.0

func _pick_wander_target() -> Vector2:
	var center: Vector2 = home_pos
	if home_pos == Vector2.ZERO:
		center = global_position
	var offset: Vector2 = Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-8.0, 8.0)) * float(Constants.TILE_W)
	return center + offset

func _walk_toward(target: Vector2, delta: float) -> void:
	var to_target: Vector2 = target - global_position
	if to_target.length() < 8.0:
		velocity = Vector2.ZERO
		return
	var dir: Vector2 = to_target.normalized()
	velocity = dir * speed
	var step: Vector2 = velocity * delta
	# Simple collision: try X then Y. Check body height (8px above feet) so
	# standing on solid ground doesn't block horizontal movement.
	var body_offset: Vector2 = Vector2(0.0, -8.0)
	var new_pos: Vector2 = global_position + Vector2(step.x, 0.0)
	if not _is_solid_at(new_pos + body_offset):
		global_position = new_pos
	else:
		new_pos = global_position + Vector2(0.0, step.y)
		if not _is_solid_at(new_pos + body_offset):
			global_position = new_pos
		else:
			velocity = Vector2.ZERO

func _is_solid_at(pos: Vector2) -> bool:
	var cell: Vector2i = Constants.screen_to_tile(pos)
	var w: WorldData = null
	if Combat != null:
		w = Combat.world
	if w == null:
		return false
	var tile: int = w.get_tile(cell.x, 0, cell.y)
	if tile == Constants.T_AIR:
		return false
	# Furniture and pylons are props: walkable, never load-bearing.
	if tile in [Constants.T_DOOR, Constants.T_IRON_DOOR, Constants.T_DOOR_OPEN,
			Constants.T_CHAIR, Constants.T_TABLE, Constants.T_CAMPFIRE,
			Constants.T_CANDLE, Constants.T_LANTERN, Constants.T_BED,
			Constants.T_CHEST, Constants.T_FURNACE, Constants.T_ANVIL,
			Constants.T_ALCHEMY_TABLE, Constants.T_LOOM, Constants.T_SAWMILL,
			Constants.T_WORKBENCH,
			Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
			Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
			Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL]:
		return false
	return true

func _current_velocity() -> Vector2:
	return velocity

func _say_ambient() -> void:
	_last_speech = Time.get_ticks_msec() / 1000.0
	# Pick a random line from dialogue
	var dlg: Dictionary = _load_dialogue()
	if dlg.is_empty():
		return
	var pool: Array = []
	var hour: float = DayNight != null and DayNight.hour() or 12.0
	var is_night: bool = hour >= 20.0 or hour < 6.0
	if is_night and dlg.has("night"):
		pool = dlg["night"]
	elif dlg.has("day"):
		pool = dlg["day"]
	if pool.is_empty():
		return
	var line: String = String(pool[_rng.randi() % pool.size()])
	if bubble != null:
		bubble.text = line
		bubble._t = 0.0
		bubble.visible = true

func _load_dialogue() -> Dictionary:
	var path: String = def.get("dialogue", "")
	if path.is_empty():
		return {}
	if ResourceLoader.exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			return parsed
	return {}

func interact() -> void:
	if Town != null:
		Town.call("open_talk", npc_id)
