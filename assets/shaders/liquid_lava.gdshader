shader_type canvas_item;

// Liquid lava surface shader — slow viscous flow with heat glow distortion.
// Distorts the lava texture over time and adds an emissive orange glow that
// pulses like bubbling magma.

uniform float time_scale : hint_range(0.1, 5.0) = 1.0;
uniform float flow_speed : hint_range(0.0, 3.0) = 0.6;
uniform float glow_intensity : hint_range(0.0, 2.0) = 1.2;
uniform vec3 base_color : source_color = vec3(1.0, 0.353, 0.165);
uniform vec3 hot_color : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 dark_color : source_color = vec3(0.541, 0.125, 0.063);
uniform float alpha : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	vec2 uv = UV;

	// Slow directional flow (lava creeps left-down).
	vec2 flow = vec2(uv.x + TIME * flow_speed * 0.1, uv.y + TIME * flow_speed * 0.05);
	float heat = sin(flow.x * 6.283 * 1.5 + TIME * flow_speed * 2.0) * 0.5 + 0.5;
	heat += sin(flow.y * 6.283 * 2.0 - TIME * flow_speed * 1.5) * 0.3 + 0.2;
	heat = clamp(heat, 0.0, 1.0);

	// Mix from dark cooled crust to hot molten core based on heat.
	vec3 col = mix(dark_color, base_color, heat * 0.6);
	col = mix(col, hot_color, heat * heat * glow_intensity * 0.3);

	// Emissive glow — hottest parts bloom.
	float glow = pow(heat, 3.0) * glow_intensity;
	col += vec3(0.6, 0.25, 0.05) * glow;

	COLOR = vec4(col, alpha);
}
