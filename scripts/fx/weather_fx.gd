extends CanvasLayer
class_name WeatherFX

var _rain: CPUParticles2D
var _snow: CPUParticles2D

func _ready() -> void:
	layer = 100
	name = "WeatherFX"
	_build_rain()
	_build_snow()


func _build_rain() -> void:
	_rain = CPUParticles2D.new()
	_rain.name = "Rain"
	_rain.emitting = false
	_rain.amount = 1200
	_rain.lifetime = 0.8
	_rain.one_shot = false
	_rain.direction = Vector2(-0.2, 1.0)
	_rain.spread = 15.0
	_rain.initial_velocity_min = 600
	_rain.initial_velocity_max = 800
	_rain.gravity = Vector2(100, 1200)
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 1.5
	_rain.color = Color(0.7, 0.8, 1.0, 0.5)
	_rain.z_index = 200
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(1400, 900)
	_rain.position = Vector2(640, -200)
	add_child(_rain)


func _build_snow() -> void:
	_snow = CPUParticles2D.new()
	_snow.name = "Snow"
	_snow.emitting = false
	_snow.amount = 400
	_snow.lifetime = 2.5
	_snow.direction = Vector2(0.0, 1.0)
	_snow.spread = 30.0
	_snow.initial_velocity_min = 40
	_snow.initial_velocity_max = 80
	_snow.gravity = Vector2(20, 60)
	_snow.scale_amount_min = 1.0
	_snow.scale_amount_max = 2.5
	_snow.color = Color(1.0, 1.0, 1.0, 0.8)
	_snow.z_index = 200
	_snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_snow.emission_rect_extents = Vector2(1400, 900)
	_snow.position = Vector2(640, -200)
	add_child(_snow)

func _process(_delta: float) -> void:
	if not Weather:
		_rain.emitting = false
		_snow.emitting = false
		return
	var t = Weather.current_type
	if t == "rain":
		_rain.emitting = true
		_rain.amount = 800
		_snow.emitting = false
	elif t == "storm":
		_rain.emitting = true
		_rain.amount = 1600
		_snow.emitting = false
	elif t == "snow" or t == "blizzard":
		_snow.emitting = true
		_rain.emitting = false
		if t == "blizzard":
			_snow.amount = 800
		else:
			_snow.amount = 400
	else:
		_rain.emitting = false
		_snow.emitting = false
	# Follow camera
	var cam = get_viewport().get_camera_2d()
	if cam != null:
		_rain.global_position = cam.global_position + Vector2(0, -200)
		_snow.global_position = cam.global_position + Vector2(0, -200)
