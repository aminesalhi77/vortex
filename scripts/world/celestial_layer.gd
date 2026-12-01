extends CanvasLayer
class_name CelestialLayer

var _stars_rect: ColorRect
var _stars_mat: ShaderMaterial
var _drawer: Node2D
var _moon_tex: Texture2D
var _player: Node = null
var _world = null

func _ready() -> void:
	layer = -15
	name = "Celestial"
	_moon_tex = load("res://assets/sky/moon_phases.png") if ResourceLoader.exists("res://assets/sky/moon_phases.png") else null
	_build_stars()
	_build_drawer()
	_resolve_owner()

func _resolve_owner() -> void:
	var root := get_parent()
	if root == null:
		return
	var p: Variant = root.get("player")
	if p is Node:
		_player = p as Node
	var w: Variant = root.get("world")
	if w != null:
		_world = w

func _build_stars() -> void:
	_stars_rect = ColorRect.new()
	_stars_rect.name = "Stars"
	_stars_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader = load("res://assets/shaders/stars.gdshader") if ResourceLoader.exists("res://assets/shaders/stars.gdshader") else null
	if shader:
		_stars_mat = ShaderMaterial.new()
		_stars_mat.shader = shader
		_stars_rect.material = _stars_mat
	add_child(_stars_rect)

func _build_drawer() -> void:
	_drawer = Node2D.new()
	_drawer.name = "Drawer"
	_drawer.set_script(load("res://scripts/world/celestial_drawer.gd"))
	_drawer.set("moon_tex", _moon_tex)
	add_child(_drawer)

func _process(_delta: float) -> void:
	# hide underground
	if Combat and Combat.has_method("player_combat") and Combat.player_combat and Combat.player_combat.has_method("is_underground"):
		visible = not Combat.player_combat.is_underground()
	else:
		visible = true
	
	if _stars_mat and DayNight:
		var s = DayNight.sample()
		var stars_a = float(s.get("stars", 0.0))
		# Altitude override: stars always visible in space (Z >= 3880).
		if _player != null:
			var pz: int = int(_player.get_tile_pos().y)
			if pz >= 3880:
				stars_a = 1.0
		_stars_mat.set_shader_parameter("alpha", stars_a)
		# get seed safely
		var seedv = 12345.0
		if Combat and Combat.world and "world_seed" in Combat.world:
			seedv = float(Combat.world.world_seed)
		elif Combat and Combat.world and "seed" in Combat.world:
			seedv = float(Combat.world.seed)
		elif GameSession and GameSession.has_method("get_seed"):
			seedv = float(GameSession.get_seed())
		_stars_mat.set_shader_parameter("seed", seedv)
		var vp = get_viewport()
		if vp:
			_stars_mat.set_shader_parameter("resolution", vp.get_visible_rect().size)
