shader_type canvas_item;

uniform vec4 sky_top : source_color = vec4(0.23,0.47,0.78,1.0);
uniform vec4 sky_horizon : source_color = vec4(0.81,0.86,0.95,1.0);
uniform float curve = 1.4;

void fragment() {
	vec2 uv = UV;
	float y = pow(1.0 - uv.y, curve);
	vec4 col = mix(sky_horizon, sky_top, y);
	COLOR = col;
}
