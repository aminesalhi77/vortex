extends CanvasLayer
class_name CloudLayer

var _clouds: Array[Sprite2D] = []

func _ready() -> void:
	layer = -12
	name = "CloudLayer"
	_spawn_clouds()
	set_process(true)


func _spawn_clouds() -> void:
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	for i in range(15):
		var spr = Sprite2D.new()
		spr.modulate = Color(1,1,1,0.8)
		spr.position = Vector2(rng.randf_range(-400, 1600), rng.randf_range(50, 200))
		spr.scale = Vector2(rng.randf_range(0.8, 1.4), rng.randf_range(0.8, 1.2))
		spr.z_index = -12
		add_child(spr)
		_clouds.append(spr)


func _process(delta: float) -> void:
	var cam = get_viewport().get_camera_2d()
	var cam_x = cam.global_position.x if cam != null else 0
	for i in range(_clouds.size()):
		var c = _clouds[i]
		var speed = 10.0 + float(i) * 2.0
		c.position.x += speed * delta
		if c.position.x > cam_x + 1000:
			c.position.x = cam_x - 1000
		if Weather:
			var t = Weather.current_type
			if t == "rain" or t == "storm":
				c.modulate = c.modulate.lerp(Color(0.4,0.4,0.5,0.7), 0.05)
			else:
				c.modulate = c.modulate.lerp(Color(1,1,1,0.8), 0.05)
