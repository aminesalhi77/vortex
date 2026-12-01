extends Node

## LiquidSystem — runtime liquid effects (water & lava).
##
## Single autoload node that owns two CPUParticles2D emitters (water + lava)
## and spawns splash/drip/ember particles at liquid-air boundaries around the
## player. Also exposes splash() so DroppedItem and the player can trigger
## impact splashes when they hit liquid.
##
## Water particles fall faster than lava particles (gravity 1.5 vs 1.0).
## Lava emits slow-rising heat embers.

const TILE := 16

var water_particles: CPUParticles2D
var lava_particles: CPUParticles2D
var _player: Node = null
var _world = null

# Liquid system is active when this many seconds have passed since the last
# splash. Prevents rapid-fire splash spam while swimming.
var _splash_cooldown: float = 0.0


func _ready() -> void:
	name = "LiquidSystem"
	set_process(true)

	# --- Water particles: splashes, drips, bubbles ---
	water_particles = CPUParticles2D.new()
	water_particles.name = "WaterParticles"
	water_particles.emitting = false
	water_particles.one_shot = false
	water_particles.amount = 200
	water_particles.lifetime = 0.9
	water_particles.initial_velocity_min = 10.0
	water_particles.initial_velocity_max = 40.0
	water_particles.direction = Vector2(0, -1)
	water_particles.spread = 30.0
	water_particles.gravity = Vector2(0, 980)   # faster fall than lava
	water_particles.scale_amount_min = 0.4
	water_particles.scale_amount_max = 0.8
	water_particles.color = Color(0.3, 0.6, 0.9, 0.7)
	water_particles.z_index = 150
	water_particles.emission_shape = 2   # EMISSION_SHAPE_RECTANGLE
	water_particles.emission_rect_extents = Vector2(64, 16)
	add_child(water_particles)

	# --- Lava particles: drips, embers, heat glow ---
	lava_particles = CPUParticles2D.new()
	lava_particles.name = "LavaParticles"
	lava_particles.emitting = false
	lava_particles.one_shot = false
	lava_particles.amount = 150
	lava_particles.lifetime = 1.5
	lava_particles.initial_velocity_min = 5.0
	lava_particles.initial_velocity_max = 15.0
	lava_particles.direction = Vector2(0, -1)
	lava_particles.spread = 20.0
	lava_particles.gravity = Vector2(0, 650)   # slower fall than water (viscous)
	lava_particles.scale_amount_min = 0.6
	lava_particles.scale_amount_max = 1.2
	lava_particles.color = Color(1.0, 0.4, 0.1, 0.8)
	lava_particles.z_index = 150
	lava_particles.emission_shape = 2   # EMISSION_SHAPE_RECTANGLE
	lava_particles.emission_rect_extents = Vector2(64, 16)
	add_child(lava_particles)


func _process(delta: float) -> void:
	_splash_cooldown = maxf(_splash_cooldown - delta, 0.0)

	if _player == null or _world == null:
		return

	# Continuous ambient emission at liquid-air boundaries near the player.
	_emit_boundary_particles()

	# Drips from liquid overhangs (liquid with air below).
	_emit_drip_particles()


# Trigger a splash at world position. Used by DroppedItem on impact and by
# the player on liquid entry.
func splash(pos: Vector2, liquid: String) -> void:
	if _splash_cooldown > 0.0:
		return
	_splash_cooldown = 0.25

	if liquid == "water":
		water_particles.emission_rect_extents = Vector2(40, 24)
		water_particles.position = pos
		water_particles.emitting = true
		water_particles.restart()
		if AudioManager != null:
			AudioManager.play_sfx_2d("water_splash")
	elif liquid == "lava":
		lava_particles.emission_rect_extents = Vector2(40, 24)
		lava_particles.position = pos
		lava_particles.emitting = true
		lava_particles.restart()
		if AudioManager != null:
			AudioManager.play_sfx_2d("lava_bubble")


# --- Continuous boundary emission ---

func _emit_boundary_particles() -> void:
	var tp: Vector2 = _player.get_tile_pos()
	var cx: int = int(floorf(tp.x))
	var cz: int = int(floorf(tp.y))

	# Scan a 9x9 tile block around the player for liquid-air boundaries.
	var emitted: int = 0
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var x := cx + dx
			var z := cz + dz
			var tile: int = _world.get_tile(x, 0, z)
			if tile == Constants.T_WATER:
				if _is_air(_world.get_tile(x, 0, z + 1)) or _is_air(_world.get_tile(x + 1, 0, z)) or _is_air(_world.get_tile(x - 1, 0, z)):
					_water_particle_at(x, z)
					emitted += 1
			elif tile == Constants.T_LAVA:
				if _is_air(_world.get_tile(x, 0, z + 1)) or _is_air(_world.get_tile(x + 1, 0, z)) or _is_air(_world.get_tile(x - 1, 0, z)):
					_lava_particle_at(x, z)
					emitted += 1
			if emitted > 8:
				return


func _emit_drip_particles() -> void:
	var tp: Vector2 = _player.get_tile_pos()
	var cx: int = int(floorf(tp.x))
	var cz: int = int(floorf(tp.y))

	# Liquid with air directly below = drip source.
	var emitted: int = 0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var x := cx + dx
			var z := cz + dz
			var tile: int = _world.get_tile(x, 0, z)
			var below: int = _world.get_tile(x, 0, z + 1)
			if tile == Constants.T_WATER and _is_air(below):
				_water_drip_at(x, z)
				emitted += 1
			elif tile == Constants.T_LAVA and _is_air(below):
				_lava_drip_at(x, z)
				emitted += 1
			if emitted > 6:
				return


func _water_particle_at(tx: int, tz: int) -> void:
	var pos: Vector2 = Vector2(
		float(tx) * float(TILE) + float(TILE) * 0.5,
		-float(tz) * float(TILE)
	)
	water_particles.position = pos
	water_particles.emitting = true


func _lava_particle_at(tx: int, tz: int) -> void:
	var pos: Vector2 = Vector2(
		float(tx) * float(TILE) + float(TILE) * 0.5,
		-float(tz) * float(TILE)
	)
	lava_particles.position = pos
	lava_particles.emitting = true


func _water_drip_at(tx: int, tz: int) -> void:
	var pos: Vector2 = Vector2(
		float(tx) * float(TILE) + float(TILE) * 0.5,
		-float(tz + 1) * float(TILE)
	)
	water_particles.position = pos
	water_particles.emitting = true


func _lava_drip_at(tx: int, tz: int) -> void:
	var pos: Vector2 = Vector2(
		float(tx) * float(TILE) + float(TILE) * 0.5,
		-float(tz + 1) * float(TILE)
	)
	lava_particles.position = pos
	lava_particles.emitting = true


func _is_air(tile: int) -> bool:
	return tile == Constants.T_AIR


# Called by main.gd when the player is ready.
func set_player(player: Node, world = null) -> void:
	_player = player
	if world != null:
		_world = world
