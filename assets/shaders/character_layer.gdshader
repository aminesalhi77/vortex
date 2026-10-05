shader_type canvas_item;
render_mode blend_premul_alpha;

// ============================================================
//	character_layer — palette lookup + sharp-pixel filter (task 15b)
// ============================================================
// 15_character_creation.md §6.4. Every CharacterRig layer uses this shader.
// The texture is an INDEX MAP: R = slot*8 + shade (A = 0 empty). The colour
// comes from the 8x32 palette (column = shade, row = slot), shared by every
// layer of one rig through one ShaderMaterial.
//
// Sharp filter: 4 texelFetch taps around the nearest texel corner, each turned
// into a colour FIRST (never blend raw indices: that gives garbage colours),
// premultiplied, then blended with the weights clamp((uv - seam) / fwidth(uv),
// -0.5, 0.5). At whole-number scales this is plain nearest; at any other scale
// every art pixel stays visible (no dropped eyes at 720p, no shimmer at zoom).
//
// The texture filter on the sprite must be LINEAR so fwidth() is meaningful;
// the taps themselves are texelFetch, so filtering never touches the indices.

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform bool sharp = true;                 // false = plain nearest (creation preview at 4x)
uniform bool glow_only = false;            // Glow copies: only slot 21 (+ glow_slot_extra)
uniform int glow_slot_extra = -1;          // a selected glowing skin pattern (slot 2-4)
uniform float glow_boost = 0.18;           // Glow copies are lifted toward white a little
uniform float flash = 0.0;                 // 0..1 white flash (hurt, race change)
uniform float shade_dim = 0.0;             // 0..1 darken (back limbs of armor overlays if wanted)

varying vec4 v_color;

void vertex() {
	v_color = COLOR;
}

// One index sample -> premultiplied colour (or clear).
vec4 decode(vec4 s) {
	if (s.a < 0.5) {
		return vec4(0.0);
	}
	int idx = int(round(s.r * 255.0));
	int slot = idx / 8;
	int shade = idx - slot * 8;
	if (glow_only && slot != 21 && slot != glow_slot_extra) {
		return vec4(0.0);
	}
	vec4 c = texelFetch(palette, ivec2(shade, slot), 0);
	if (glow_only) {
		c.rgb = mix(c.rgb, vec3(1.0), glow_boost);
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	c.rgb *= (1.0 - shade_dim);
	return vec4(c.rgb * c.a, c.a);
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	vec2 px = UV * vec2(size);
	vec4 col;
	if (sharp) {
		vec2 seam = floor(px + 0.5);
		vec2 w = clamp((px - seam) / max(fwidth(px), vec2(1e-4)), -0.5, 0.5) + 0.5;
		ivec2 b = ivec2(seam) - ivec2(1);
		ivec2 hi = size - ivec2(1);
		vec4 c00 = decode(texelFetch(TEXTURE, clamp(b, ivec2(0), hi), 0));
		vec4 c10 = decode(texelFetch(TEXTURE, clamp(b + ivec2(1, 0), ivec2(0), hi), 0));
		vec4 c01 = decode(texelFetch(TEXTURE, clamp(b + ivec2(0, 1), ivec2(0), hi), 0));
		vec4 c11 = decode(texelFetch(TEXTURE, clamp(b + ivec2(1, 1), ivec2(0), hi), 0));
		col = mix(mix(c00, c10, w.x), mix(c01, c11, w.x), w.y);
	} else {
		col = decode(texelFetch(TEXTURE, clamp(ivec2(floor(px)), ivec2(0), size - ivec2(1)), 0));
	}
	// modulate (premultiplied)
	COLOR = vec4(col.rgb * v_color.rgb * v_color.a, col.a * v_color.a);
}
