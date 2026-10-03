class_name SkyLayer
extends Node2D

# ============================================================
#	Sky — gradient, sun and drifting clouds
# ============================================================
# Painted in screen space, not world space, so the sun holds still while the
# player walks. Everything fades out once the camera drops far enough below the
# surface that open sky could not possibly be in view.

const SKY_TOP := Color(0.290, 0.478, 0.722)      # #4a7ab8
const SKY_HORIZON := Color(0.910, 0.784, 0.596)  # #e8c898
const SUN_COLOR := Color(1.0, 0.96, 0.82)
const SUN_RADIUS := 30.0
const SUN_GLOW := 96.0
const CLOUD_COLOR := Color(1, 1, 1, 0.82)
const CLOUD_COUNT := 8
const CLOUD_SPEED := 5.0
const CLOUD_MIN_PUFFS := 3
const CLOUD_MAX_PUFFS := 5
const CLOUD_WRAP := 1600.0

# Depth below the local surface at which the sky is fully hidden. Matches the
# 700 cutoff that Constants.background_color_for_z() already uses for the void.
const HIDE_DEPTH := 14

# The depth-based cull and the underground biome reveal pull in opposite
# directions: the spec asks for the surface background to be gone by ~20 tiles
# down AND for topsoil to be visible at 100. One black band satisfies both, so
# surface art fades out over SURFACE_FADE_START..SURFACE_FADE_END and the
# underground art fades back in over UNDER_REVEAL_START..UNDER_REVEAL_END,
# leaving pure void in between.
const UNDERGROUND_VOID := Color(0.020, 0.020, 0.031)  # #050508
const SURFACE_FADE_START := 2.0
const SURFACE_FADE_END := 12.0
const UNDER_REVEAL_START := 40.0
const UNDER_REVEAL_END := 100.0
const FADE_SPEED := 2.5  # per second, ≈0.4s to traverse
const CROSSFADE_TIME := 0.6

# Horizontal scroll rate as a fraction of camera movement. Kept low so the
# parallax reads as depth rather than as a sliding backdrop.
const PARALLAX := 0.1

# Drawn width as a multiple of the viewport. Higher = more parallax runway before
# the wrap, at the cost of cropping the plate vertically.
const BG_OVERSCAN := 1.6

# Reserved for a later time-of-day pass. Declared and left at 1.0 (no tint).
var time_of_day_tint: float = 1.0

# Biome name → painterly background. These files are JPEG data, not PNG, despite
# what the source art was named — Godot's PNG importer rejects them outright with
# ERR_FILE_CORRUPT, so the extension must match the bytes.
const BIOME_FILES := {
	"verdant_hills": "res://assets/reference/backgrounds/biome_01_verdant_hills.jpeg",
	"forest": "res://assets/reference/backgrounds/biome_02_forest.jpeg",
	"desert": "res://assets/reference/backgrounds/biome_03_desert.jpeg",
	"tundra": "res://assets/reference/backgrounds/biome_04_tundra.jpeg",
	"topsoil": "res://assets/reference/backgrounds/biome_05_topsoil.jpeg",
	"stonebeds": "res://assets/reference/backgrounds/biome_06_stonebeds.jpeg",
	"crystal": "res://assets/reference/backgrounds/biome_07_crystal.jpeg",
	"fungal": "res://assets/reference/backgrounds/biome_08_fungal.jpeg",
	"ash": "res://assets/reference/backgrounds/biome_09_ash.jpeg",
	"mouth": "res://assets/reference/backgrounds/biome_10_mouth.jpeg",
}

# _pick_biome() id → name, for the surface band only.
const SURFACE_BIOME_NAMES := ["verdant_hills", "forest", "desert", "tundra"]

# Underground backgrounds follow the generator's layers (task 14a):
# WorldData.layer_name_at() returns one of WorldGenConfig.LAYER_NAMES, and the
# underground ones are the keys of the background table above. The first
# TOPSOIL_ART_DEPTH tiles keep the surface art, as before.
const TOPSOIL_ART_DEPTH := 10

const BG_CANVAS_LAYER := -50

var _textures: Dictionary = {}
var _missing: Array[String] = []
var _bg_root: CanvasLayer = null
var _back: TextureRect = null
var _front: TextureRect = null
var _current_biome: String = ""
var _biome_strength: float = 0.0
var _fade_t: float = 1.0
var _player: Node = null
# Untyped on purpose: WorldData is a RefCounted, not a Node, so a Node-typed slot
# would reject it at assignment.
var _world = null

var _clouds: Array[Dictionary] = []
var _width: float = 1152.0
var _height: float = 648.0
var _visibility: float = 1.0
var _proc_alpha: float = 1.0


func _ready() -> void:
	z_index = -100
	_build_clouds()
	_load_backgrounds()
	_build_background_layer()
	_resolve_owner()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_resize)
	_on_resize()


# Every painterly background is loaded once at boot. Anything absent is recorded
# and left to fall back to the procedural sky rather than being retried per frame.
func _load_backgrounds() -> void:
	_textures.clear()
	_missing.clear()
	for key: Variant in BIOME_FILES:
		var name: String = String(key)
		var path: String = String(BIOME_FILES[key])
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		if tex == null:
			_missing.append(name)
			print("[SkyLayer] MISSING background '%s' (%s) — using procedural sky" % [
				name, path])
		else:
			_textures[name] = tex
			print("[SkyLayer] loaded background '%s' %dx%d" % [
				name, tex.get_width(), tex.get_height()])
	if not _missing.is_empty():
		print("[SkyLayer] %d/%d backgrounds missing: %s" % [
			_missing.size(), BIOME_FILES.size(), ", ".join(_missing)])
	else:
		print("[SkyLayer] all %d backgrounds loaded, no fallback needed" % BIOME_FILES.size())


# Two overlapping rects: _front is the incoming biome, _back the outgoing one.
# Swapping roles on each change is what turns a hard cut into a crossfade.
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
	r.visible = false
	_bg_root.add_child(r)
	return r


# The scene root owns both the player and the world, and main.gd is off-limits
# for this task, so they are read off the parent rather than injected.
func _resolve_owner() -> void:
	var root := get_parent()
	if root == null:
		return
	# get() returns a plain Variant, and the two are not even the same kind of
	# object: `player` is a Node, `world` is a RefCounted. A null slot comes back
	# as a null RefCounted rather than a null Node, hence the separate checks.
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
	for c: Dictionary in _clouds:
		# Keep each cloud's horizontal phase as a fraction of the width so the
		# layout survives a window resize without re-randomising.
		c["x"] = float(c["fx"]) * _width
	_layout_backgrounds()
	queue_redraw()


func _build_clouds() -> void:
	_clouds.clear()
	for i in CLOUD_COUNT:
		var puffs: int = CLOUD_MIN_PUFFS + (i % (CLOUD_MAX_PUFFS - CLOUD_MIN_PUFFS + 1))
		var shapes: Array = []
		for p in puffs:
			shapes.append({
				"ox": randf_range(-46.0, 46.0),
				"oy": randf_range(-13.0, 13.0),
				"r": randf_range(17.0, 31.0),
			})
		_clouds.append({
			"fx": randf(),
			"fy": randf_range(0.08, 0.44),
			"scale": randf_range(0.75, 1.35),
			"shapes": shapes,
		})


func set_visibility(v: float) -> void:
	var clamped: float = clampf(v, 0.0, 1.0)
	if is_equal_approx(clamped, _visibility):
		return
	_visibility = clamped
	queue_redraw()


func _process(delta: float) -> void:
	if _visibility > 0.0:
		for c: Dictionary in _clouds:
			c["fx"] = fmod(float(c["fx"]) + (CLOUD_SPEED * delta / maxf(_width, 1.0)), 1.0)
			if float(c["fx"]) < 0.0:
				c["fx"] = 1.0
		queue_redraw()
	_update_background(delta)


# ============================================================
#	Painterly biome backgrounds
# ============================================================

func _update_background(delta: float) -> void:
	if _front == null or _back == null:
		return
	# _ready() runs while main.gd is still assembling the tree, so the player
	# does not exist yet. Re-resolve until it does rather than reading once.
	if _player == null or _world == null:
		_resolve_owner()
	if _player == null or _world == null:
		return

	var tile: Vector2 = _player.get_tile_pos()
	var px: int = int(floor(tile.x))
	var pz: int = int(_player.current_z)
	var surface: int = _world.get_surface_z(px, 0)
	var depth: int = surface - pz

	var biome: String = current_biome(px, pz)
	if biome != _current_biome:
		_current_biome = biome
		_begin_crossfade(biome)

	_biome_strength = move_toward(
		_biome_strength, _target_strength(biome, depth), FADE_SPEED * delta)
	if _fade_t < 1.0:
		_fade_t = minf(_fade_t + (delta / CROSSFADE_TIME), 1.0)
	_apply_crossfade()
	_layout_backgrounds()

	# The procedural sky is the fallback and also the fill behind a partially
	# faded painterly image, so it hands over exactly as the art arrives.
	var has_art: bool = _textures.has(_current_biome)
	var art: float = _biome_strength if has_art else 0.0
	_proc_alpha = _visibility * (1.0 - art) * time_of_day_tint
	if not is_equal_approx(_proc_alpha, 0.0):
		queue_redraw()


# Which background the player is standing in. The surface band follows the
# horizontal biome so walking cross-country crossfades; everything deeper
# follows the generated layer the player is standing in.
func current_biome(player_x: int, player_z: int) -> String:
	if _world == null:
		return "verdant_hills"
	var surface: int = _world.get_surface_z(player_x, 0)
	var depth: int = surface - player_z
	if depth < TOPSOIL_ART_DEPTH:
		var id: int = int(_world._pick_biome(player_x, 0))
		if id >= 0 and id < SURFACE_BIOME_NAMES.size():
			return String(SURFACE_BIOME_NAMES[id])
		return "verdant_hills"
	var layer: String = _world.layer_name_at(player_x, player_z)
	if layer == "sky":
		return "verdant_hills"
	return layer


# How strongly the background should show at this depth: 1 at the surface, 0 in
# the void band, back to 1 once the underground art takes over.
func _target_strength(biome: String, depth: int) -> float:
	if depth < 10:
		return 1.0
	if depth < SURFACE_FADE_START:
		return 1.0
	if depth <= SURFACE_FADE_END:
		var t: float = (float(depth) - SURFACE_FADE_START) / (SURFACE_FADE_END - SURFACE_FADE_START)
		return clampf(1.0 - t, 0.0, 1.0)
	var u: float = (float(depth) - UNDER_REVEAL_START) / (UNDER_REVEAL_END - UNDER_REVEAL_START)
	return clampf(u, 0.0, 1.0)


# Push the outgoing art to _back and the incoming art to _front, then run the
# fade from the back rect's previous texture to the front rect's new one.
func _begin_crossfade(biome: String) -> void:
	var prev: Texture2D = _front.texture
	var new_tex: Texture2D = _textures.get(biome, null) as Texture2D
	# The outgoing art keeps drawing underneath; the incoming one fades up over it.
	_set_tex(_back, prev)
	_set_tex(_front, new_tex)
	_fade_t = 0.0
	if prev == null:
		# Nothing to fade out from (first biome of the session): show it outright.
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


# Scale-to-cover with the overflow cropped off by the rect bounds, then slide
# horizontally by the parallax offset. Vertical is anchored: no vertical scroll.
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
	# Plain cover-scaling leaves almost no horizontal runway: these plates are
	# 1376px wide and the viewport is ~1152, so the overflow is ~9px and the
	# parallax would wrap every few pixels of walking, reading as a jitter.
	# Overscan horizontally so there is real distance to travel before the wrap.
	var min_scale_x: float = (_width * BG_OVERSCAN) / ts.x
	var scale: float = maxf(maxf(_width / ts.x, _height / ts.y), min_scale_x)
	var drawn: Vector2 = ts * scale
	r.size = drawn
	# Wrap rather than accumulate: cam_x runs to six figures and a raw multiply
	# would eventually jitter. The overflow beyond the viewport is the runway.
	var runway: float = maxf(drawn.x - _width, 1.0)
	var offset: float = fposmod(cam_x * PARALLAX, runway)
	r.position = Vector2(-offset, (_height - drawn.y) * 0.5)
	r.visible = _biome_strength > 0.001 and r.modulate.a > 0.001


func _draw() -> void:
	if _proc_alpha <= 0.0:
		return
	_draw_gradient()
	_draw_sun()
	_draw_clouds()


# Vertical band across the top of the screen: deep blue overhead easing into a
# warm horizon. Baked as a thin gradient texture because CanvasItem has no
# built-in gradient fill.
func _draw_gradient() -> void:
	var tex := _gradient_texture()
	draw_texture_rect(tex, Rect2(0.0, 0.0, _width, _height * 0.75), false,
		Color(1, 1, 1, _proc_alpha))


var _grad_tex: ImageTexture = null


func _gradient_texture() -> ImageTexture:
	if _grad_tex != null:
		return _grad_tex
	var h := 64
	var img := Image.create(1, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t: float = float(y) / float(h - 1)
		img.set_pixel(0, y, SKY_TOP.lerp(SKY_HORIZON, t))
	_grad_tex = ImageTexture.create_from_image(img)
	return _grad_tex


# Bright disk with a soft radial glow, parked in the upper right.
func _draw_sun() -> void:
	var center := Vector2(_width * 0.78, _height * 0.18)
	var glow := _glow_texture()
	draw_texture_rect(glow, Rect2(
		center - Vector2(SUN_GLOW, SUN_GLOW),
		Vector2(SUN_GLOW * 2.0, SUN_GLOW * 2.0),
	), false, Color(1, 1, 1, 0.55 * _proc_alpha))
	draw_circle(center, SUN_RADIUS, Color(SUN_COLOR.r, SUN_COLOR.g, SUN_COLOR.b, _proc_alpha))
	draw_circle(center, SUN_RADIUS * 0.82, Color(1, 1, 1, 0.9 * _proc_alpha))


var _sun_tex: ImageTexture = null


func _glow_texture() -> ImageTexture:
	if _sun_tex != null:
		return _sun_tex
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in size:
		for x in size:
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * a
			img.set_pixel(x, y, Color(1.0, 0.95, 0.78, a))
	_sun_tex = ImageTexture.create_from_image(img)
	return _sun_tex


# Each cloud is a few overlapping circles, which reads softer than a sprite and
# costs nothing to generate.
func _draw_clouds() -> void:
	for c: Dictionary in _clouds:
		var cx: float = float(c["fx"]) * _width
		var cy: float = float(c["fy"]) * _height
		var s: float = float(c["scale"])
		for shape: Dictionary in c["shapes"]:
			var p := Vector2(
				cx + float(shape["ox"]) * s,
				cy + float(shape["oy"]) * s,
			)
			draw_circle(p, float(shape["r"]) * s, Color(CLOUD_COLOR.r, CLOUD_COLOR.g, CLOUD_COLOR.b, CLOUD_COLOR.a * _proc_alpha))
