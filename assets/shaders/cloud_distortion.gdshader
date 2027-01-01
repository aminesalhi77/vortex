shader_type canvas_item;

// Cloud distortion shader — animates cloud UVs with a slow drift and a
// subtle turbulence noise so clouds look like they're billowing, not just
// sliding linearly.

uniform float time_scale : hint_range(0.1, 5.0) = 1.0;
uniform float drift_x : hint_range(-2.0, 2.0) = 0.5;
uniform float drift_y : hint_range(-1.0, 1.0) = 0.1;
uniform float turbulence : hint_range(0.0, 2.0) = 0.8;
uniform float alpha : hint_range(0.0, 1.0) = 0.7;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;

	// Slow drift plus turbulence noise for billowing motion.
	float t = TIME * time_scale;
	float n = hash(uv * 3.0 + vec2(t * 0.3, t * 0.2));
	vec2 offset = vec2(
		t * drift_x + n * turbulence * 0.5,
		t * drift_y + n * turbulence * 0.3
	);
	vec2 shifted = uv + offset * 0.02;

	// Sample the cloud texture (alpha channel defines cloud shape).
	vec4 tex = texture(TEXTURE, shifted);

	// Tint and apply alpha.
	vec3 col = tint * tex.rgb;
	float a = tex.a * alpha;

	COLOR = vec4(col, a);
}
