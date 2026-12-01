class_name BiomeEffects
extends RefCounted

# ============================================================================
#	Runtime biome effects (task 14l)
# ============================================================================
#	Read-only lookups the player (and later enemies) ask every physics step.
#	Every number comes from data/biomes.json "effects":
#	  floor_friction {tile: mult}  FRICTION x mult while standing on that tile
#	  accel          {tile: mult}  ACCEL x mult while standing on that tile
#	  move_mult      {tile: mult}  walk speed x mult while standing on that tile
#	  gravity_mult   number        GRAVITY x this inside the biome (Space)
#	  max_fall_mult  number        MAX_FALL x this inside the biome
#	Tile effects are merged over every biome into one table, so ice is
#	slippery wherever it is (a block the player placed included) and mud is
#	slow in Mirefen, Drowned Hollows and Rot Marsh alike. Body effects
#	(gravity) belong to the biome the player is in.
# ============================================================================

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
