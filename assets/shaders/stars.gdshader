shader_type canvas_item;

uniform float alpha : hint_range(0,1) = 0.0;
uniform float seed = 12345.0;
uniform vec2 resolution = vec2(1280,720);
uniform vec2 parallax_x = vec2(0.0,0.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = FRAGCOORD.xy / resolution;
	float t = TIME * 1.2;
	vec2 grid = floor(FRAGCOORD.xy / 24.0);
	float h = hash(grid + seed);
	float star = 0.0;
	if (h > 0.98) {
		float tw = 0.5 + 0.5 * sin(t * (1.0 + h*2.0) + h*6.28);
		star = smoothstep(0.8, 1.0, h) * tw;
	}
	vec3 col = vec3(0.9,0.9,1.0) * star;
	COLOR = vec4(col, star * alpha);
}
