extends CanvasLayer

## Real cloud system — two layers with wind, weather integration, shadows and
# day/night tinting.
#
# Cirrus (high): thin, streaky, fast-moving, semi-transparent.
# Cumulus (low): puffy, rounded, slower, more opaque, casts shadows on terrain.

const TILE := 16

var _cirrus: Array[Sprite2D] = []
var _cumulus: Array[Sprite2D] = []
var _shadows: Array[ColorRect] = []
var _cirrus_mat: ShaderMaterial
var _cumulus_mat: ShaderMaterial
var _cloud_shadow_mat: ShaderMaterial

# Per-layer wind (px/s).
var _cirrus_wind: float = 45.0
var _cumulus_wind: float = 18.0

# Weather-driven overrides.
var _weather_mult: float = 1.0   # density multiplier from Weather
var _sky_dim: float = 0.0        # 0 = clear day, 1 = night


func _ready() -> void:
	layer = -12
	name = "CloudLayer"
	set_process(true)
	_build_shaders()
	_spawn_cirrus()
	_spawn_cumulus()
	_spawn_shadows()


func _build_shaders() -> void:
	_cirrus_mat = ShaderMaterial.new()
	_cirrus_mat.shader = load("res://assets/shaders/clouds_improved.gdshader")
	_cirrus_mat.set_shader_parameter("drift_x", -0.3)
	_cirrus_mat.set_shader_parameter("drift_y", 0.2)
	_cirrus_mat.set_shader_parameter("turbulence", 1.5)
	_cirrus_mat.set_shader_parameter("alpha", 0.8)
	_cirrus_mat.set_shader_parameter("tint", Color(0.95, 0.97, 1.0))
	_cirrus_mat.set_shader_parameter("CLOUD_LAYERS", 3)
	_cirrus_mat.set_shader_parameter("layer_speed_mult[0]", 0.5)
	_cirrus_mat.set_shader_parameter("layer_speed_mult[1]", 1.0)
	_cirrus_mat.set_shader_parameter("layer_speed_mult[2]", 1.8)
	_cirrus_mat.set_shader_parameter("layer_turbulence[0]", 1.0)
	_cirrus_mat.set_shader_parameter("layer_turbulence[1]", 2.0)
	_cirrus_mat.set_shader_parameter("layer_turbulence[2]", 3.0)
	_cirrus_mat.set_shader_parameter("layer_alpha[0]", 0.6)
	_cirrus_mat.set_shader_parameter("layer_alpha[1]", 0.8)
	_cirrus_mat.set_shader_parameter("layer_alpha[2]", 0.9)

	_cumulus_mat = ShaderMaterial.new()
	_cumulus_mat.shader = load("res://assets/shaders/clouds_improved.gdshader")
	_cumulus_mat.set_shader_parameter("drift_x", -0.3)
	_cumulus_mat.set_shader_parameter("drift_y", 0.2)
	_cumulus_mat.set_shader_parameter("turbulence", 1.5)
	_cumulus_mat.set_shader_parameter("alpha", 0.8)
	_cumulus_mat.set_shader_parameter("tint", Color(0.95, 0.97, 1.0))
	_cumulus_mat.set_shader_parameter("CLOUD_LAYERS", 3)
	_cumulus_mat.set_shader_parameter("layer_speed_mult[0]", 0.5)
	_cumulus_mat.set_shader_parameter("layer_speed_mult[1]", 1.0)
	_cumulus_mat.set_shader_parameter("layer_speed_mult[2]", 1.8)
	_cumulus_mat.set_shader_parameter("layer_turbulence[0]", 1.0)
	_cumulus_mat.set_shader_parameter("layer_turbulence[1]", 2.0)
	_cumulus_mat.set_shader_parameter("layer_turbulence[2]", 3.0)
	_cumulus_mat.set_shader_parameter("layer_alpha[0]", 0.6)
	_cumulus_mat.set_shader_parameter("layer_alpha[1]", 0.8)
	_cumulus_mat.set_shader_parameter("layer_alpha[2]", 0.9)


func _spawn_cirrus() -> void:
	# High thin clouds: many, fast, semi-transparent.
	for i in range(24):
		var spr = Sprite2D.new()
		spr.name = "Cirrus%d" % i
		spr.texture = _load_cloud_tex("cirrus")
		spr.material = _cirrus_mat
		spr.scale = Vector2(randf_range(1.2, 2.2), randf_range(0.3, 0.6))
		spr.z_index = -11
		spr.position = Vector2(
			randf_range(-800, 2400),
			randf_range(40, 160)
		)
		add_child(spr)
		_cirrus.append(spr)


func _spawn_cumulus() -> void:
	# Low puffy clouds: fewer, slower, more opaque, cast shadows.
	for i in range(10):
		var spr = Sprite2D.new()
		spr.name = "Cumulus%d" % i
		spr.texture = _load_cloud_tex("cumulus")
		spr.material = _cumulus_mat
		spr.scale = Vector2(randf_range(1.0, 1.8), randf_range(0.8, 1.4))
		spr.z_index = -11
		spr.position = Vector2(
			randf_range(-600, 1800),
			randf_range(150, 320)
		)
		spr.set_meta("_cloud_phase", randf_range(0.0, 6.283))
		add_child(spr)
		_cumulus.append(spr)


func _spawn_shadows() -> void:
	# Darkening quads below cumulus clouds, cast on terrain.
	for i in range(10):
		var shadow = ColorRect.new()
		shadow.name = "CloudShadow%d" % i
		shadow.color = Color(0.0, 0.0, 0.0, 0.0)
		shadow.z_index = -5
		shadow.visible = false
		add_child(shadow)
		_shadows.append(shadow)


func _load_cloud_tex(kind: String) -> Texture2D:
	# Use the existing rain_cloud tile texture as the cloud sprite source.
	# Falls back to a generated white blob if missing.
	var path: String = ""
	if kind == "cirrus":
		path = "res://assets/tiles/vortex/rain_cloud_16x16.png"
	elif kind == "cumulus":
		path = "res://assets/tiles/vortex/rain_cloud_16x16.png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	# Generate a soft white blob as fallback.
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 32.0
	var cy := 32.0
	for x in 64:
		for y in 64:
			var dx := float(x) - cx
			var dy := float(y) - cy
			var d := sqrt(dx * dx + dy * dy)
			if d < 24.0:
				var a := 1.0 - d / 24.0
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * 0.6))
	var tex := ImageTexture.create_from_image(img)
	return tex


func _process(delta: float) -> void:
	# Update weather-driven density.
	_weather_mult = 1.0
	if Weather:
		_weather_mult = Weather.cloud_cover()
		_sky_dim = Weather.sky_dim()
	else:
		_sky_dim = 0.0

	# Day/night tint from DayNight.
	var tint: Color = Color(1.0, 1.0, 1.0)
	if DayNight:
		var period: String = DayNight.period() if DayNight.has_method("period") else "day"
		if period == "night":
			tint = Color(0.3, 0.35, 0.5, 1.0)
		elif period == "dawn" or period == "dusk":
			tint = Color(1.0, 0.7, 0.5, 1.0)

	var cam = get_viewport().get_camera_2d()
	var cam_x: float = cam.global_position.x if cam != null else 0.0

	# --- Cirrus layer ---
	_update_clouds(_cirrus, _cirrus_wind, _cirrus_mat, tint, cam_x, _weather_mult * 0.6, delta)

	# --- Cumulus layer ---
	_update_clouds(_cumulus, _cumulus_wind, _cumulus_mat, tint, cam_x, _weather_mult * 0.9, delta)

	# --- Cloud shadows ---
	_update_shadows(cam_x)


func _update_clouds(clouds: Array[Sprite2D], wind: float, base_mat: ShaderMaterial, tint: Color, cam_x: float, density_mult: float, delta: float) -> void:
	# One material per layer, shared by every sprite so they batch: set it once.
	# (Sprite2D has no set_shader_parameter; the old per-sprite call errored and
	# skipped the rest of the loop, so the clouds never moved.)
	base_mat.set_shader_parameter("alpha", _layer_alpha(base_mat) * density_mult * tint.a)
	base_mat.set_shader_parameter("tint", tint)
	for spr in clouds:
		spr.position.x += wind * delta

		# Wrap horizontally around the camera.
		if spr.position.x > cam_x + 1000:
			spr.position.x = cam_x - 1000 - randf_range(0, 400)
		elif spr.position.x < cam_x - 1000:
			spr.position.x = cam_x + 1000 + randf_range(0, 400)

		# Vertical drift for cumulus (gentle bobbing).
		if clouds == _cumulus:
			var phase: float = float(spr.get_meta("_cloud_phase", 0.0))
			spr.position.y += sin(Time.get_ticks_msec() / 1000.0 * 0.5 + phase) * 0.5 * delta


# The layer's base alpha, remembered the first time so the weather multiplier
# never compounds frame after frame.
func _layer_alpha(mat: ShaderMaterial) -> float:
	if not mat.has_meta("base_alpha"):
		mat.set_meta("base_alpha", float(mat.get_shader_parameter("alpha")))
	return float(mat.get_meta("base_alpha"))


func _update_shadows(cam_x: float) -> void:
	if not Weather:
		return
	var cover: float = Weather.cloud_cover()
	if cover < 0.15:
		for s in _shadows:
			s.visible = false
		return

	var cam = get_viewport().get_camera_2d()
	var cam_x2: float = cam.global_position.x if cam != null else 0.0

	for i in range(_shadows.size()):
		if i < _cumulus.size():
			var spr: Sprite2D = _cumulus[i]
			var shadow: ColorRect = _shadows[i]
			shadow.visible = true
			shadow.position = Vector2(spr.position.x - 48, spr.position.y + 60)
			shadow.size = Vector2(spr.scale.x * 64.0, spr.scale.y * 16.0)
			var a: float = cover * 0.35 * 0.6
			shadow.color = Color(0.0, 0.0, 0.0, a)
		else:
			_shadows[i].visible = false
