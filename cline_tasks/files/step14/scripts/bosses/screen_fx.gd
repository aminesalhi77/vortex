class_name ScreenFX
extends CanvasLayer
## Full-screen boss effects: hit/phase flashes, darkness (Cinderbrand, Ignited),
## blindness circle (Long Night, Smoke Blind), status-coloured screen edge, the
## Seasick wobble and the Silence's grey-out. One shader over the screen texture,
## only switched on while something is active. Bosses (autoload) drives it.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 flash_col = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float dark = 0.0;
uniform vec2 blind_pos = vec2(0.5);
uniform float blind_r = 0.0;
uniform vec2 vp = vec2(1280.0, 720.0);
uniform float wobble = 0.0;
uniform float gray = 0.0;
uniform float time_s = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	if (wobble > 0.0) {
		uv += vec2(sin(uv.y * 11.0 + time_s * 2.2), cos(uv.x * 7.0 + time_s * 1.6)) * 0.005 * wobble;
	}
	vec3 c = texture(screen_tex, uv).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(g) * vec3(0.92, 0.94, 1.0), gray);
	float v = distance(SCREEN_UV, vec2(0.5));
	c = mix(c, edge.rgb, edge.a * 0.22 * smoothstep(0.45, 0.85, v));
	c *= 1.0 - dark * smoothstep(0.12, 0.7, v);
	if (blind_r > 0.0) {
		float d = distance(SCREEN_UV * vp, blind_pos * vp);
		c *= 1.0 - 0.96 * smoothstep(blind_r * 0.6, blind_r, d);
	}
	c = mix(c, flash_col.rgb, flash_col.a);
	COLOR = vec4(c, 1.0);
}
"""

var rect: ColorRect
var _mat: ShaderMaterial
var _flash_col: Color = Color(1, 1, 1, 0)
var _flash_t: float = 0.0
var _flash_len: float = 0.1
var _t: float = 0.0
var _active: bool = false


func _ready() -> void:
	layer = 1
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	rect.material = _mat
	rect.visible = false
	add_child(rect)


func flash(c: Color, t: float) -> void:
	_flash_col = c
	_flash_len = maxf(t, 0.02)
	_flash_t = _flash_len


## screen_pos: the player on screen (viewport px). blind_px: 0 = not blind.
func set_state(screen_pos: Vector2, blind_px: float, dark: float, tint: Color, wobble: float, gray: float) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var flash_a: float = 0.0
	if _flash_t > 0.0:
		flash_a = 0.55 * (_flash_t / _flash_len)
	_active = flash_a > 0.0 or blind_px > 0.0 or dark > 0.01 or tint.a > 0.0 or wobble > 0.0 or gray > 0.0
	rect.visible = _active
	if not _active:
		return
	_mat.set_shader_parameter("flash_col", Color(_flash_col.r, _flash_col.g, _flash_col.b, flash_a))
	_mat.set_shader_parameter("edge", tint)
	_mat.set_shader_parameter("dark", clampf(dark, 0.0, 0.9))
	_mat.set_shader_parameter("vp", vp)
	_mat.set_shader_parameter("blind_pos", screen_pos / vp)
	_mat.set_shader_parameter("blind_r", blind_px)
	_mat.set_shader_parameter("wobble", wobble)
	_mat.set_shader_parameter("gray", gray)
	_mat.set_shader_parameter("time_s", _t)


func _process(delta: float) -> void:
	_t += delta
	if _flash_t > 0.0:
		_flash_t -= delta


func is_active() -> bool:
	return _active
