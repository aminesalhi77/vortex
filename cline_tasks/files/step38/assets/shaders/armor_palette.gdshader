// armor_palette.gdshader — one shader for every worn armor overlay (task 38).
//
// The overlay PNGs carry no colour. Each pixel stores:
//   R = shade index 0..5 (0, 51, 102, 153, 204, 255)
//   G = role: 0 base, 85 accent, 170 glow, 255 outline/void
// This shader rebuilds two 6-step ramps from the piece's own icon_color and
// icon_accent — the same formula as the icon generator (class_armor._ramp), so
// what the player wears matches the inventory icon exactly.
//
// 176 overlay textures cover all 480 pieces; nothing is baked per set.
shader_type canvas_item;

uniform vec3 base_color : source_color = vec3(0.37, 0.21, 0.13);
uniform vec3 accent_color : source_color = vec3(0.48, 0.29, 0.18);
// 0..1, driven by the set bonus layer: T5/NG+ pulse, Colossus, Pyre and similar.
uniform float glow : hint_range(0.0, 1.0) = 0.0;
// Back limbs are drawn darker so the near and far leg read apart.
uniform float shade : hint_range(0.0, 1.0) = 1.0;

const vec3 OUTLINE = vec3(0.102, 0.102, 0.180);

vec3 rgb2hls(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float l = (mx + mn) * 0.5;
	if (mx == mn) { return vec3(0.0, l, 0.0); }
	float d = mx - mn;
	float s = l <= 0.5 ? d / (mx + mn) : d / (2.0 - mx - mn);
	float rc = (mx - c.r) / d;
	float gc = (mx - c.g) / d;
	float bc = (mx - c.b) / d;
	float h;
	if (c.r == mx) { h = bc - gc; }
	else if (c.g == mx) { h = 2.0 + rc - bc; }
	else { h = 4.0 + gc - rc; }
	h = fract(h / 6.0);
	return vec3(h, l, s);
}

float hls_v(float m1, float m2, float hue) {
	hue = fract(hue);
	if (hue < 1.0 / 6.0) { return m1 + (m2 - m1) * hue * 6.0; }
	if (hue < 0.5) { return m2; }
	if (hue < 2.0 / 3.0) { return m1 + (m2 - m1) * (2.0 / 3.0 - hue) * 6.0; }
	return m1;
}

vec3 hls2rgb(float h, float l, float s) {
	if (s == 0.0) { return vec3(l); }
	float m2 = l <= 0.5 ? l * (1.0 + s) : l + s - l * s;
	float m1 = 2.0 * l - m2;
	return vec3(hls_v(m1, m2, h + 1.0 / 3.0), hls_v(m1, m2, h), hls_v(m1, m2, h - 1.0 / 3.0));
}

// Step i (0..5) of the ramp built from one colour. Mirrors class_armor._ramp.
vec3 ramp(vec3 col, int i, float lift) {
	vec3 hls = rgb2hls(col);
	float offs[6] = float[6](-0.24, -0.15, -0.06, 0.05, 0.19, 0.34);
	float mid = clamp(hls.y + lift, 0.30, 0.70);
	float t = float(i) / 5.0;
	float shift = (0.5 - t) * 0.06;
	float hue = (hls.x < 0.55 || hls.x > 0.9) ? hls.x + shift : hls.x - shift;
	float lum = clamp(mid + offs[i], 0.04, 0.97);
	float sat = min(1.0, hls.z * (0.9 + 0.25 * (1.0 - abs(t - 0.5))));
	if (t > 0.85) { sat *= 0.65; }
	return hls2rgb(fract(hue), lum, sat);
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	if (src.a < 0.5) { discard; }
	int i = int(round(src.r * 5.0));
	float role = src.g;
	vec3 col;
	if (role > 0.83) {
		col = OUTLINE;
	} else if (role > 0.5) {
		col = ramp(accent_color, i, 0.18);
		col = mix(col, vec3(1.0), 0.25 * glow);
	} else if (role > 0.17) {
		col = ramp(accent_color, i, 0.0);
	} else {
		col = ramp(base_color, i, 0.0);
	}
	col = mix(col, col + vec3(0.25), glow * float(i) / 5.0 * 0.4);
	COLOR = vec4(col * shade, src.a) * COLOR;
}
