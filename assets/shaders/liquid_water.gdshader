shader_type canvas_item;

// Liquid water surface shader — gentle wave motion via two overlapping sine
// waves, vertical displacement of the top edge, and a subtle brightness pulse
// that reads as surface shimmer.

uniform float time_scale : hint_range(0.1, 5.0) = 1.0;
uniform float amplitude : hint_range(0.0, 4.0) = 1.5;
uniform float speed_x : hint_range(0.0, 4.0) = 1.2;
uniform float speed_y : hint_range(0.0, 4.0) = 0.8;
uniform vec3 base_color : source_color = vec3(0.22, 0.46, 0.80);
uniform vec3 crest_color : source_color = vec3(0.45, 0.70, 0.95);
uniform float alpha : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	vec2 uv = UV;
	vec2 uv2 = uv * 0.5;

	// Two overlapping wave patterns for natural surface motion.
	float wave1 = sin((uv.x * 0.7 + uv.y * 0.3 + TIME * speed_x) * 6.283) * 0.5 + 0.5;
	float wave2 = sin((uv.x * 0.4 - uv.y * 0.6 + TIME * speed_y) * 6.283 + 2.0) * 0.5 + 0.5;
	float combined = (wave1 + wave2) * 0.5;

	// Vertical surface displacement — only affects the top band of the tile.
	float surface_y = uv.y * combined * amplitude / 16.0;

	// Color mix between base and crest based on wave phase.
	vec3 col = mix(base_color, crest_color, combined);
	col *= 0.9 + 0.1 * sin(TIME * 3.0 * time_scale + uv.x * 10.0);

	// Slight darkening toward the bottom edge for depth.
	float depth_fade = 1.0 - uv.y * 0.25;
	col *= depth_fade;

	COLOR = vec4(col, alpha);
}
