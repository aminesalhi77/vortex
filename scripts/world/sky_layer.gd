class_name SkyLayer
extends Node2D

# ============================================================
#	SkyLayer — painted biome backgrounds only
# ============================================================
# The ONLY thing this layer draws is the Texture2D loaded from BIOME_FILES,
# stretched to cover the screen. When the player goes underground (Z < SEA_LEVEL),
# the sprite is tinted dark: Color(0.2, 0.2, 0.25). No procedural clouds, sun,
# moon, or gradient gradient — just painted biome plates.

const SEA_LEVEL := 3600

# Depth below the local surface at which the sky is considered underground.
const HIDE_DEPTH := 14

# Dark tint applied when the player is underground.
const UNDERGROUND_TINT := Color(0.2, 0.2, 0.25)

const PARALLAX := 0.1
const BG_OVERSCAN := 1.6
const FADE_SPEED := 2.5
const CROSSFADE_TIME := 0.6
const BG_CANVAS_LAYER := -100

# Biome name → painterly background file.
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

# Depth bands below the surface, matching the spec:
#   6-120 topsoil · 120-600 stonebeds · 600-1400 crystal
#   1400-2400 fungal · 2400-3200 ash · 3200+ mouth
const DEPTH_BANDS: Array[int] = [6, 120, 600, 1400, 2400, 3200]
const DEPTH_BAND_ART: Array[String] = [
	"topsoil", "stonebeds", "crystal", "fungal", "ash", "mouth",
]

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

func _ready() -> void:
	z_index = -100
	_load_backgrounds()
	_build_background_layer()
	_resolve_owner()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_resize)
	_on_resize()


# Every painterly background is loaded once at boot.
func _load_backgrounds() -> void:
	_textures.clear()
	for key: Variant in BIOME_FILES:
		var name: String = String(key)
		var path: String = String(BIOME_FILES[key])
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		if tex == null:
			print("[SkyLayer] MISSING background '%s' (%s)" % [name, path])
		else:
			_textures[name] = tex


# Two overlapping rects for crossfade between biomes.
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


# Read player and world references off the parent (main.gd is off-limits).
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
	queue_redraw()


func set_visibility(v: float) -> void:
	var clamped: float = clampf(v, 0.0, 1.0)
	if is_equal_approx(clamped, _visibility):
		return
	_visibility = clamped
	queue_redraw()


# Determine which background biome the player is standing in.
func current_biome(player_x: int, player_z: int) -> String:
	if _world == null:
		return "verdant_hills"
	var depth: int = depth_at(player_x, player_z)
	if depth < 0:
		var id: int = int(_world._pick_biome(player_x, 0))
		if id >= 0 and id < SURFACE_BIOME_NAMES.size():
			return String(SURFACE_BIOME_NAMES[id])
		return "verdant_hills"
	var band: int = DEPTH_BANDS.size() - 1
	for i in DEPTH_BANDS.size():
		if depth < DEPTH_BANDS[i]:
			band = i - 1
			break
	if band < 0:
		band = 0
	return DEPTH_BAND_ART[band]


# Tiles below the local surface. Negative above ground.
func depth_at(player_x: int, player_z: int) -> int:
	if _world == null:
		return 0
	return int(_world.get_surface_z(player_x, 0)) - player_z


# Is the player underground (below surface)?
func _is_underground() -> bool:
	if _player == null or _world == null:
		return false
	var tile: Vector2 = _player.get_tile_pos()
	var px: int = int(floor(tile.x))
	var pz: int = int(_player.current_z)
	return pz < SEA_LEVEL


func _process(delta: float) -> void:
	if _front == null or _back == null:
		return
	if _player == null or _world == null:
		_resolve_owner()
	if _player == null or _world == null:
		return

	var tile: Vector2 = _player.get_tile_pos()
	var px: int = int(floor(tile.x))
	var pz: int = int(_player.current_z)

	var biome: String = current_biome(px, pz)
	if biome != _current_biome:
		var path: String = BIOME_FILES.get(biome, "(missing)")
		print("[SkyLayer] Current Biome: ", biome, " | Texture Path: ", path)
		_current_biome = biome
		_begin_crossfade(biome)

	_biome_strength = move_toward(_biome_strength, 1.0, FADE_SPEED * delta)
	if _fade_t < 1.0:
		_fade_t = minf(_fade_t + (delta / CROSSFADE_TIME), 1.0)
	_apply_crossfade()
	_layout_backgrounds()

	# Apply underground tint: dark below SEA_LEVEL, white above.
	var under: bool = _is_underground()
	var tint: Color = UNDERGROUND_TINT if under else Color(1, 1, 1)
	_back.modulate = tint * Color(1.0, 1.0, 1.0, _back.modulate.a) if _back != null else Color(1, 1, 1)
	_front.modulate = tint * Color(1.0, 1.0, 1.0, _front.modulate.a) if _front != null else Color(1, 1, 1)


# Push the outgoing art to _back and the incoming art to _front.
func _begin_crossfade(biome: String) -> void:
	var prev: Texture2D = _front.texture
	var new_tex: Texture2D = _textures.get(biome, null) as Texture2D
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


# Scale-to-cover with parallax offset.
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
	var scale: float = maxf(maxf(_width / ts.x, _height / ts.y), min_scale_x)
	var drawn: Vector2 = ts * scale
	r.size = drawn
	var runway: float = maxf(drawn.x - _width, 0.0)
	var offset: float = clampf(cam_x * PARALLAX, 0.0, runway)
	r.position = Vector2(-offset, (_height - drawn.y) * 0.5)
	r.visible = _biome_strength > 0.001 and r.modulate.a > 0.001


func _draw() -> void:
	return
