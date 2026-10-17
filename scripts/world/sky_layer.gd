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

# Depth below the local surface at which the procedural sky is fully hidden.
const HIDE_DEPTH := 14

# Base fill for the background layer, painted UNDER the biome plates. The plates
# are opaque, so this normally never shows through; it exists so the sky-blue
# clear colour cannot shine through the screen while two plates crossfade.
#
# WorldRenderer deliberately paints no backdrop of its own any more. Its solid
# void fill lived in the default canvas layer, in FRONT of this one, so it hid
# every underground plate behind a flat dark blue box.
const UNDERGROUND_VOID := Color(0.020, 0.020, 0.031)  # #050508
const FADE_SPEED := 2.5  # per second, ≈0.4s to traverse
const CROSSFADE_TIME := 0.6

## Fallback colours when a biome backdrop is missing. Keyed by
## WorldGenConfig layer index, plus -1 for "above the surface" (sky).
const LAYER_FALLBACK := {
	-1: Color(0.45, 0.65, 0.90),   # sky (surface + above)
	0:  Color(0.34, 0.24, 0.16),   # Topsoil (brown dirt)
	1:  Color(0.22, 0.21, 0.24),   # Stonebeds (grey stone)
	2:  Color(0.28, 0.22, 0.38),   # Crystal (purple)
	3:  Color(0.30, 0.20, 0.30),   # Fungal (dark magenta)
	4:  Color(0.28, 0.14, 0.10),   # Ash (dark red)
	5:  Color(0.05, 0.03, 0.10),   # Mouth (near black),
}

## Look up the fallback colour for a given world layer.
static func _fallback_for_layer(layer: int) -> Color:
	return LAYER_FALLBACK.get(layer, LAYER_FALLBACK[-1])

# Horizontal scroll rate as a fraction of CAMERA movement — and camera movement
# only. It is deliberately not a function of player.facing, player.scale or any
# movement direction: standing still and turning must never shift the backdrop.
const PARALLAX := 0.1

# Drawn width as a multiple of the viewport. Higher = more parallax runway before
# the plate runs out and parks at its edge, at the cost of cropping it vertically.
const BG_OVERSCAN := 1.6

# Reserved for a later time-of-day pass. Declared and left at 1.0 (no tint).
var time_of_day_tint: float = 1.0

# Biome name → painterly background. These files are JPEG data, not PNG, despite
# what the source art was named — Godot's PNG importer rejects them outright with
# ERR_FILE_CORRUPT, so the extension must match the bytes.
const BIOME_FILES := {
	"verdant": "biome_01_verdant_hills.jpeg",
	"wildwood": "biome_02_forest.jpeg",
	"dunes": "biome_03_desert.jpeg",
	"frostreach": "biome_04_tundra.jpeg",
	"topsoil": "biome_05_topsoil.jpeg",
	"stonebeds": "biome_06_stonebeds.jpeg",
	"crystal": "biome_07_crystal.jpeg",
	"fungal": "biome_08_fungal.jpeg",
	"ash": "biome_09_ash.jpeg",
	"mouth": "biome_10_mouth.jpeg",
	"mirefen": "biome_11_mirefen.jpeg",
	"crag": "biome_12_crag.jpeg",
	"coast": "biome_13_coast.jpeg",
	
	"sky_islands": "biome_14_sky_islands.jpeg",
	"space": "biome_15_space.jpeg",
	"hollow_roots": "biome_16_hollow_roots.jpeg",
	"buried_halls": "biome_17_buried_halls.jpeg",
	"rime_caverns": "biome_18_rime_caverns.jpeg",
	"drowned_hollows": "biome_19_drowned_hollows.jpeg",
	"granite_deeps": "biome_20_granite_deeps.jpeg",
	"tidecaves": "biome_21_tidecaves.jpeg",
	
	"old_mines": "biome_22_old_mines.jpeg",
	"silkveil_nests": "biome_23_silkveil_nests.jpeg",
	"bone_pits": "biome_24_bone_pits.jpeg",
	"echo_chasms": "biome_25_echo_chasms.jpeg",
	"amethyst_deeps": "biome_26_amethyst_deeps.jpeg",
	"prism_lakes": "biome_27_prism_lakes.jpeg",
	"singing_hollows": "biome_28_singing_hollows.jpeg",
	"glowcap_forest": "biome_29_glowcap_forest.jpeg",
	"rot_marsh": "biome_30_rot_marsh.jpeg",
	"chitin_hive": "biome_31_chitin_hive.jpeg",
	"basalt_colonnade": "biome_32_basalt_colonnade.jpeg",
	"magma_sea": "biome_33_magma_sea.jpeg",
	"charred_forest": "biome_34_charred_forest.jpeg",
	"forge_ruins": "biome_35_forge_ruins.jpeg",
	"obsidian_spires": "biome_36_obsidian_spires.jpeg",
	"impossible_gardens": "biome_37_impossible_gardens.jpeg",
	"void_reefs": "biome_38_void_reefs.jpeg"
}

# _pick_biome() id → name, for the surface band only.
const SURFACE_BIOME_NAMES := ["verdant_hills", "forest", "desert", "tundra"]

# The surface band runs down to this depth, measured from the local surface. The
# first background band starts here.
const SURFACE_BAND_DEPTH := 6

# Depth bands below the surface, matching the spec:
#   6-120 topsoil · 120-600 stonebeds · 600-1400 crystal
#   1400-2400 fungal · 2400-3200 ash · 3200+ mouth
# Each entry is the depth the band STARTS at. The last one has no upper bound.
const DEPTH_BANDS: Array[int] = [6, 120, 600, 1400, 2400, 3200]
const DEPTH_BAND_ART: Array[String] = [
	"topsoil", "stonebeds", "crystal", "fungal", "ash", "mouth",
]

const BG_CANVAS_LAYER := -50

# The procedural sky is painted by this Control, which lives inside _bg_root —
# a real CanvasLayer — so it is in SCREEN space. SkyLayer itself is a Node2D in
# the default canvas layer: its own _draw() is in WORLD coordinates and landed
# ~57,600 px below the player, which is why the sky read black (bug B3).
class ProcSky extends Control:
	var owner_layer: SkyLayer = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if owner_layer == null:
			return
		owner_layer.paint_procedural(self)

var _textures: Dictionary = {}
var _missing: Array[String] = []
var _bg_root: CanvasLayer = null
var _void_fill: ColorRect = null
var _proc_sky: ProcSky = null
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
# Swapping roles on each change is what turns a hard cut into a crossfade. The
# void ColorRect underneath them is opaque backing: without it the sky-blue
# clear colour shows through whenever a plate is mid-fade.
func _build_background_layer() -> void:
	_bg_root = CanvasLayer.new()
	_bg_root.name = "BackgroundLayer"
	_bg_root.layer = BG_CANVAS_LAYER
	add_child(_bg_root)
	_void_fill = ColorRect.new()
	_void_fill.name = "VoidFill"
	_void_fill.color = UNDERGROUND_VOID
	_void_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_void_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_root.add_child(_void_fill)
	_proc_sky = ProcSky.new()
	_proc_sky.name = "ProcSky"
	_proc_sky.owner_layer = self
	_bg_root.add_child(_proc_sky)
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
	_redraw_proc()


# A fixed seed, so the cloud layout is the same in every session and a
# screenshot comparison means something. main_menu.gd's backdrop does the same.
const CLOUD_SEED := 20441


func _build_clouds() -> void:
	_clouds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = CLOUD_SEED
	for i in CLOUD_COUNT:
		var puffs: int = CLOUD_MIN_PUFFS + (i % (CLOUD_MAX_PUFFS - CLOUD_MIN_PUFFS + 1))
		var shapes: Array = []
		for p in puffs:
			shapes.append({
				"ox": rng.randf_range(-46.0, 46.0),
				"oy": rng.randf_range(-13.0, 13.0),
				"r": rng.randf_range(17.0, 31.0),
			})
		_clouds.append({
			"fx": rng.randf(),
			"fy": rng.randf_range(0.08, 0.44),
			"scale": rng.randf_range(0.75, 1.35),
			"shapes": shapes,
		})


func set_visibility(v: float) -> void:
	var clamped: float = clampf(v, 0.0, 1.0)
	if is_equal_approx(clamped, _visibility):
		return
	_visibility = clamped
	queue_redraw()


# Repaint the procedural sky. SkyLayer's own _draw() is a no-op (see 1.3), so a
# bare queue_redraw() on this node repaints nothing.
func _redraw_proc() -> void:
	if _proc_sky != null:
		_proc_sky.queue_redraw()


func _process(delta: float) -> void:
	if _visibility > 0.0:
		for c: Dictionary in _clouds:
			c["fx"] = fmod(float(c["fx"]) + (CLOUD_SPEED * delta / maxf(_width, 1.0)), 1.0)
			if float(c["fx"]) < 0.0:
				c["fx"] = 1.0
		queue_redraw()
		_redraw_proc()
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

	_biome_strength = move_toward(_biome_strength, _target_strength(biome, depth), FADE_SPEED * delta)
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
		_redraw_proc()


# Which background the player is standing in.
#
# Depth is measured DOWNWARD from the local surface. This world grows Z upward
# (bedrock is z=0, the surface is around z=3600, open sky above that), so depth
# is surface - z. Getting that sign backwards is what used to strand every
# underground player on the surface plate.
#
# The surface band follows the horizontal biome so walking cross-country
# crossfades; deeper, the depth band decides.
func current_biome(player_x: int, player_z: int) -> String:
	if _world == null:
		return "verdant_hills"
	var depth: int = depth_at(player_x, player_z)
	if depth < SURFACE_BAND_DEPTH:
		var id: int = int(_world._pick_biome(player_x, 0))
		if id >= 0 and id < SURFACE_BIOME_NAMES.size():
			return String(SURFACE_BIOME_NAMES[id])
		return "verdant_hills"
	# Topmost band whose start depth this cell has passed. The last band runs to
	# the bottom of the world.
	var band: int = DEPTH_BANDS.size() - 1
	for i in DEPTH_BANDS.size():
		if depth < DEPTH_BANDS[i]:
			band = i - 1
			break
	if band < 0:
		band = 0
	return DEPTH_BAND_ART[band]


# Tiles below the local surface. Negative above ground (in the sky).
func depth_at(player_x: int, player_z: int) -> int:
	if _world == null:
		return 0
	return int(_world.get_surface_z(player_x, 0)) - player_z


# How strongly the background should show.
#
# There is no void band any more: the old code faded the art out between depth
# 12 and 40 and only brought it back by depth 100, which left a ~30 tile stretch
# of flat void under every shaft. Underground art now crossfades straight from
# the surface plate, so the strength is full everywhere the player can stand and
# only eases in right at spawn, before the first plate has been applied.
func _target_strength(_biome: String, _depth: int) -> float:
	return 1.0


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
	# parallax would run out after a few pixels of walking. Overscan
	# horizontally so there is real distance to travel before the edge shows.
	var min_scale_x: float = (_width * BG_OVERSCAN) / ts.x
	var scale: float = maxf(maxf(_width / ts.x, _height / ts.y), min_scale_x)
	var drawn: Vector2 = ts * scale
	r.size = drawn
	# CLAMP, never wrap. This offset used to be fposmod(cam_x * PARALLAX, runway),
	# which jumped the plate by a whole runway the instant cam_x crossed a
	# multiple of runway / PARALLAX. One of those multiples is cam_x == 0 — the
	# player's spawn point — so walking LEFT off spawn teleported the background
	# ~700px and read as the backdrop flipping or reversing.
	#
	# Clamping is also what makes the offset a pure, monotonic function of the
	# camera: same camera x always gives the same x, and it never depends on the
	# player's facing, scale or direction of travel. The plate parks at its edge
	# once the runway is spent, which is the honest behaviour for a finite image.
	var runway: float = maxf(drawn.x - _width, 0.0)
	var offset: float = clampf(cam_x * PARALLAX, 0.0, runway)
	r.position = Vector2(-offset, (_height - drawn.y) * 0.5)
	r.visible = _biome_strength > 0.001 and r.modulate.a > 0.001


# SkyLayer is a Node2D in the default canvas layer, so anything drawn here is in
# WORLD space and ends up wherever world origin happens to be — which is how the
# sky came to be painted ~57,600 px below the player (bug B3). The procedural sky
# is painted by the ProcSky Control inside _bg_root instead; see
# paint_procedural(). Nothing is drawn here on purpose.
func _draw() -> void:
	return


# Called by ProcSky._draw(), in SCREEN coordinates. `into` supplies the canvas
# and its size; the three helpers below draw onto it.
func paint_procedural(into: Control) -> void:
	if _proc_alpha <= 0.0:
		return
	_width = into.size.x
	_height = into.size.y
	# If the current biome has no art loaded, we're in fallback mode.
	# Underground: use layer-appropriate solid colour instead of sky gradient.
	# Above ground: keep the procedural sky (gradient + sun + clouds).
	var has_art: bool = _textures.has(_current_biome)
	if not has_art:
		var depth: int = 0
		if _player != null and _world != null:
			var tile: Vector2 = _player.get_tile_pos()
			var px: int = int(floor(tile.x))
			var pz: int = int(_player.current_z)
			depth = int(_world.get_surface_z(px, 0)) - pz
		# Depth < 6 is surface band (sky). Depth >= 6 is underground.
		if depth >= 6:
			# Underground: determine layer from depth and use fallback colour.
			var layer: int = _layer_from_depth(depth)
			var fallback: Color = _fallback_for_layer(layer)
			into.draw_rect(Rect2(0.0, 0.0, _width, _height), fallback, false, _proc_alpha)
			return
	# Surface or has art: draw the procedural sky as before.
	_draw_gradient(into)
	_draw_sun(into)
	_draw_clouds(into)


# Determine the world layer from depth (tiles below surface).
# Matches DEPTH_BANDS: [6, 120, 600, 1400, 2400, 3200]
func _layer_from_depth(depth: int) -> int:
	if depth < 120:
		return 0  # Topsoil
	elif depth < 600:
		return 1  # Stonebeds
	elif depth < 1400:
		return 2  # Crystal
	elif depth < 2400:
		return 3  # Fungal
	elif depth < 3200:
		return 4  # Ash
	else:
		return 5  # Mouth


# Vertical band across the top of the screen: deep blue overhead easing into a
# warm horizon. Baked as a thin gradient texture because CanvasItem has no
# built-in gradient fill.
func _draw_gradient(into: Control) -> void:
	var tex := _gradient_texture()
	into.draw_texture_rect(tex, Rect2(0.0, 0.0, _width, _height * 0.75), false,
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
func _draw_sun(into: Control) -> void:
	var center := Vector2(_width * 0.78, _height * 0.18)
	var glow := _glow_texture()
	into.draw_texture_rect(glow, Rect2(
		center - Vector2(SUN_GLOW, SUN_GLOW),
		Vector2(SUN_GLOW * 2.0, SUN_GLOW * 2.0),
	), false, Color(1, 1, 1, 0.55 * _proc_alpha))
	into.draw_circle(center, SUN_RADIUS, Color(SUN_COLOR.r, SUN_COLOR.g, SUN_COLOR.b, _proc_alpha))
	into.draw_circle(center, SUN_RADIUS * 0.82, Color(1, 1, 1, 0.9 * _proc_alpha))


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
func _draw_clouds(into: Control) -> void:
	for c: Dictionary in _clouds:
		var cx: float = float(c["fx"]) * _width
		var cy: float = float(c["fy"]) * _height
		var s: float = float(c["scale"])
		for shape: Dictionary in c["shapes"]:
			var p := Vector2(
				cx + float(shape["ox"]) * s,
				cy + float(shape["oy"]) * s,
			)
			into.draw_circle(p, float(shape["r"]) * s, Color(CLOUD_COLOR.r, CLOUD_COLOR.g, CLOUD_COLOR.b, CLOUD_COLOR.a * _proc_alpha))
