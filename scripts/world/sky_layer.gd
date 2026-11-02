class_name SkyLayer
extends Node2D

# ============================================================
#	SkyLayer — painted biome backgrounds only
# ============================================================

const SEA_LEVEL := 3600
const SURFACE_BUFFER_BLOCKS := 15
const UNDERGROUND_TINT := Color(0.2, 0.2, 0.25)
const BIOME_CHANGE_COOLDOWN_SEC := 1.0

const PARALLAX := 0.15
const BG_OVERSCAN := 1.6
const FADE_SPEED := 2.5
const CROSSFADE_TIME := 0.6
const BG_CANVAS_LAYER := -10

# ALL keys MUST match the strings returned by WorldData.biome_id_at()
const BIOME_FILES := {
	"verdant": "biome_01_verdant_hills.png",
	"wildwood": "biome_02_forest.png",
	"dunes": "biome_03_desert.png",
	"frostreach": "biome_04_tundra.png",
	"mirefen": "biome_11_mirefen.png",
	"crag": "biome_12_crag.png",
	"the_mouth": "biome_10_mouth.png",
	"sky_islands": "biome_14_sky_islands.png",
	"space": "biome_15_space.png",
	"hollow_roots": "biome_16_hollow_roots.png",
	"buried_halls": "biome_17_buried_halls.png",
	"rime_caverns": "biome_18_rime_caverns.png",
	"drowned_hollows": "biome_19_drowned_hollows.png",
	"granite_deeps": "biome_20_granite_deeps.png",
	"tidecaves": "biome_21_tidecaves.png",
	"old_mines": "biome_22_old_mines.png",
	"silkveil_nests": "biome_23_silkveil_nests.png",
	"bone_pits": "biome_24_bone_pits.png",
	"echo_chasms": "biome_25_echo_chasms.png",
	"amethyst_deeps": "biome_26_amethyst_deeps.png",
	"prism_lakes": "biome_27_prism_lakes.png",
	"singing_hollows": "biome_28_singing_hollows.png",
	"glowcap_forest": "biome_29_glowcap_forest.png",
	"rot_marsh": "biome_30_rot_marsh.png",
	"chitin_hive": "biome_31_chitin_hive.png",
	"basalt_colonnade": "biome_32_basalt_colonnade.png",
	"magma_sea": "biome_33_magma_sea.png",
	"charred_forest": "biome_34_charred_forest.png",
	"forge_ruins": "biome_35_forge_ruins.png",
	"obsidian_spires": "biome_36_obsidian_spires.png",
	"impossible_gardens": "biome_37_impossible_gardens.png",
	"void_reefs": "biome_38_void_reefs.png"
}

var _textures: Dictionary = {}
var _bg_root: CanvasLayer = null
var _back: TextureRect = null
var _front: TextureRect = null
var _current_biome: String = ""
var _biome_strength: float = 0.0
var _fade_t: float = 1.0
var _player: Node = null
var _world = null

var _width: float = 1152.0
var _height: float = 648.0
var _visibility: float = 1.0
var _process_t: float = 0.0
var _process_interval: float = 0.05	# 20 Hz is plenty for sky/background updates
var _last_biome_change_t: float = -BIOME_CHANGE_COOLDOWN_SEC

func set_visibility(v: float) -> void:
	var clamped: float = clampf(v, 0.0, 1.0)
	if is_equal_approx(clamped, _visibility):
		return
	_visibility = clamped
	queue_redraw()

func _ready() -> void:
	z_index = -100
	_load_backgrounds()
	_build_background_layer()
	_resolve_owner()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_resize)
	_on_resize()

func _load_backgrounds() -> void:
	_textures.clear()
	var base_path: String = "res://assets/sprites/backgrounds/"
	for key: Variant in BIOME_FILES:
		var name: String = String(key)
		var rel_path: String = String(BIOME_FILES[key])
		# strip any existing extension, try .png then .jpeg
		var base_name: String = rel_path
		if base_name.ends_with(".png"):
			base_name = base_name.substr(0, base_name.length() - 4)
		elif base_name.ends_with(".jpeg"):
			base_name = base_name.substr(0, base_name.length() - 5)
		var png_path: String = base_path + base_name + ".png"
		var jpeg_path: String = base_path + base_name + ".jpeg"
		var loaded_path: String = ""
		if ResourceLoader.exists(png_path):
			loaded_path = png_path
		elif ResourceLoader.exists(jpeg_path):
			loaded_path = jpeg_path
		if loaded_path != "":
			_textures[name] = load(loaded_path) as Texture2D
			print("[SkyLayer] Loaded background '%s'" % name)
		else:
			print("[SkyLayer] MISSING background '%s'" % name)
			# Fallback: create a dark grey ColorRect texture so we don't spam
			var fb := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			fb.fill(Color(0.15, 0.15, 0.18))
			_textures[name] = ImageTexture.create_from_image(fb)

func _build_background_layer() -> void:
	_bg_root = CanvasLayer.new()
	_bg_root.name = "BackgroundLayer"
	_bg_root.layer = BG_CANVAS_LAYER
	add_child(_bg_root)

	_back = _make_bg_rect("Back")
	_front = _make_bg_rect("Front")

func _make_bg_rect(n: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = n
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.visible = false
	_bg_root.add_child(r)
	return r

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

func _on_resize() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	_width = vp.get_visible_rect().size.x
	_height = vp.get_visible_rect().size.y
	_layout_backgrounds()

func _process(delta: float) -> void:
	if _front == null or _back == null:
		return
	if _player == null or _world == null:
		_resolve_owner()
	if _player == null or _world == null:
		return

	# Throttle expensive biome lookups to 20 Hz; keep crossfade smooth every frame.
	_process_t += delta
	var do_expensive: bool = _process_t >= _process_interval
	if do_expensive:
		_process_t = 0.0

	var tile: Vector2 = _player.get_tile_pos()
	var px: int = int(floor(tile.x))
	var pz: int = int(_player.get_tile_pos().y)
	
	var surface_z: int = int(_world.get_surface_z(px, 0))
	var depth_blocks: int = surface_z - pz

	var biome: String = ""
	if do_expensive:
		if depth_blocks < SURFACE_BUFFER_BLOCKS:
			biome = _world.biome_id_at(px, surface_z)
		else:
			biome = _world.biome_id_at(px, pz)

	var now_sec: float = Time.get_ticks_msec() / 1000.0
	if do_expensive and biome != _current_biome:
		if now_sec - _last_biome_change_t >= BIOME_CHANGE_COOLDOWN_SEC:
			_last_biome_change_t = now_sec
			_current_biome = biome
			print("[SkyLayer] Current Biome: ", biome)
			_begin_crossfade(biome)

	_biome_strength = move_toward(_biome_strength, 1.0, FADE_SPEED * delta)
	if _fade_t < 1.0:
		_fade_t = minf(_fade_t + (delta / CROSSFADE_TIME), 1.0)
	_apply_crossfade()
	_layout_backgrounds()

	var under: bool = depth_blocks >= SURFACE_BUFFER_BLOCKS
	var tint: Color = UNDERGROUND_TINT if under else Color(1, 1, 1)
	if under:
		if _back != null: _back.self_modulate = tint
		if _front != null: _front.self_modulate = tint
	else:
		# apply day/night tint from DayNight if available
		if DayNight:
			var s = DayNight.sample()
			var pt: Color = s.get("plate", Color.WHITE)
			if Weather:
				var dm = 1.0 - Weather.sky_dim() * 0.5
				pt = pt * Color(dm,dm,dm,1.0)
			if _back != null: _back.self_modulate = pt
			if _front != null: _front.self_modulate = pt
		else:
			if _back != null: _back.self_modulate = tint
			if _front != null: _front.self_modulate = tint

func _begin_crossfade(biome: String) -> void:
	var prev: Texture2D = _front.texture
	var new_tex: Texture2D = _textures.get(biome, null) as Texture2D
	if new_tex == null:
		biome = "verdant"  # fallback if biome ID not in BIOME_FILES
		new_tex = _textures.get(biome, null) as Texture2D
		
	_set_tex(_back, prev)
	_set_tex(_front, new_tex)
	_fade_t = 0.0
	if prev == null:
		_fade_t = 1.0
	_back.z_index = 0
	_front.z_index = 1

func _apply_crossfade() -> void:
	var a: float = _biome_strength
	if _fade_t >= 1.0:
		_front.modulate = Color(1.0, 1.0, 1.0, a)
		_back.modulate = Color(1.0, 1.0, 1.0, 0.0)
		return
	var t: float = _fade_t
	_front.modulate = Color(1.0, 1.0, 1.0, a * t)
	_back.modulate = Color(1.0, 1.0, 1.0, a * (1.0 - t))

func _set_tex(r: TextureRect, tex: Texture2D) -> void:
	r.texture = tex
	r.visible = tex != null and _biome_strength > 0.001

func _layout_backgrounds() -> void:
	if _front == null or _back == null:
		return
	var cam_x: float = 0.0
	var cam := get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam != null:
		cam_x = cam.global_position.x
	_fit_rect(_front, cam_x)
	_fit_rect(_back, cam_x)
	_apply_crossfade()

func _fit_rect(r: TextureRect, cam_x: float) -> void:
	var tex: Texture2D = r.texture
	if tex == null or _width <= 0.0 or _height <= 0.0:
		r.visible = false
		return
	var ts: Vector2 = tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		r.visible = false
		return
	var min_scale_x: float = (_width * BG_OVERSCAN) / ts.x
	var scale: float = maxf(maxf(_width / ts.x, _height / ts.y), min_scale_x) * 1.15
	var drawn: Vector2 = ts * scale
	r.size = drawn
	var runway: float = maxf(drawn.x - _width, 0.0)
	var offset: float = clampf(cam_x * PARALLAX, 0.0, runway)
	r.position = Vector2(-offset, (_height - drawn.y) * 0.5)
	r.visible = _biome_strength > 0.001 and r.modulate.a > 0.001