extends CanvasLayer
class_name WeatherFX

var _particles: CPUParticles2D
var _rain_mat: CanvasItemMaterial

func _ready() -> void:
	layer = 50
	name = "WeatherFX"
	_build()

func _build() -> void:
	_particles = CPUParticles2D.new()
	_particles.name = "Rain"
	_particles.emitting = false
	_particles.amount = 800
	_particles.lifetime = 1.5
	_particles.direction = Vector2(-0.1, 1.0)
	_particles.spread = 10.0
	_particles.initial_velocity_min = 400
	_particles.initial_velocity_max = 600
	_particles.gravity = Vector2(0, 800)
	_particles.scale_amount_min = 1.0
	_particles.scale_amount_max = 2.0
	_particles.color = Color(0.7,0.8,1.0,0.4)
	add_child(_particles)

func _process(_delta: float) -> void:
	if not Weather:
		return
	var t = Weather.current_type
	if t == "rain" or t == "storm":
		_particles.emitting = true
		_particles.amount = 1000 if t == "storm" else 600
	else:
		_particles.emitting = false
