shader_type canvas_item;

uniform sampler2D background_texture : hint_default_white;
uniform vec2 sun_pos = vec2(0.5, 0.3);
uniform vec2 moon_pos = vec2(0.5, 0.3);
uniform float sun_radius = 0.05;
uniform float moon_radius = 0.04;
uniform float time_of_day = 0.0;
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec4 moon_color : source_color = vec4(0.9, 0.9, 1.0, 1.0);
uniform bool sun_visible = true;
uniform bool moon_visible = false;

void fragment() {
	vec4 bg = texture(TEXTURE, UV);
	// determine if pixel is sky (bright/high saturation)
	float luma = dot(bg.rgb, vec3(0.299, 0.587, 0.114));
	float is_sky = step(0.4, bg.b + bg.g * 0.5) * step(luma, 0.95);
	// also check if it's not very dark
	is_sky = clamp(is_sky + step(0.5, bg.b), 0.0, 1.0);
	
	vec2 uv = UV;
	vec4 result = bg;
	
	if (sun_visible) {
		float dist = distance(uv, sun_pos);
		if (dist < sun_radius && is_sky > 0.3) {
			float falloff = 1.0 - smoothstep(0.0, sun_radius, dist);
			result = mix(bg, sun_color, falloff * 0.9);
		}
	}
	if (moon_visible) {
		float dist_m = distance(uv, moon_pos);
		if (dist_m < moon_radius && is_sky > 0.2) {
			float falloff = 1.0 - smoothstep(0.0, moon_radius, dist_m);
			result = mix(bg, moon_color, falloff * 0.8);
		}
	}
	
	COLOR = result;
}
