shader_type canvas_item;

uniform sampler2D background_texture : hint_default_white;
uniform vec2 sun_pos = vec2(0.5, 0.3);
uniform vec2 moon_pos = vec2(0.5, 0.3);
uniform float sun_radius = 0.05;
uniform float moon_radius = 0.04;
uniform bool sun_visible = true;
uniform bool moon_visible = false;
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec4 moon_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 bg = texture(TEXTURE, UV);
	float brightness = length(bg.rgb);
	vec2 uv = UV;
	vec4 result = bg;
	
	if (brightness > 0.6 && sun_visible) {
		float dist = distance(uv, sun_pos);
		if (dist < sun_radius) {
			float falloff = 1.0 - smoothstep(0.0, sun_radius, dist);
			result = mix(bg, sun_color, falloff * 0.9);
		}
	}
	if (brightness > 0.6 && moon_visible) {
		float dist_m = distance(uv, moon_pos);
		if (dist_m < moon_radius) {
			float falloff = 1.0 - smoothstep(0.0, moon_radius, dist_m);
			result = mix(bg, moon_color, falloff * 0.9);
		}
	}
	
	COLOR = result;
}
