shader_type canvas_item;
render_mode unshaded;

// Full-screen backdrop blur for the inventory sheet. Needs a BackBufferCopy in
// the tree below this node — the screen texture is only valid once the frame
// has been captured.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

// Radius in screen pixels. Settings drives this later; the sheet keeps a
// single uniform so it can be tuned without touching the UI script.
uniform float blur_amount : hint_range(0.0, 12.0, 0.05) = 2.0;

// Dark tint laid over the blurred game so the sheet reads clearly.
uniform vec3 tint_color : source_color = vec3(0.02, 0.02, 0.05);
uniform float tint_amount : hint_range(0.0, 1.0, 0.01) = 0.45;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * blur_amount;
	vec4 sum = texture(screen_tex, UV + vec2(-px.x, -px.y));
	sum += texture(screen_tex, UV + vec2(0.0, -px.y));
	sum += texture(screen_tex, UV + vec2(px.x, -px.y));
	sum += texture(screen_tex, UV + vec2(-px.x, 0.0));
	sum += texture(screen_tex, UV);
	sum += texture(screen_tex, UV + vec2(px.x, 0.0));
	sum += texture(screen_tex, UV + vec2(-px.x, px.y));
	sum += texture(screen_tex, UV + vec2(0.0, px.y));
	sum += texture(screen_tex, UV + vec2(px.x, px.y));
	vec4 col = sum / 9.0;
	col.rgb = mix(col.rgb, tint_color, tint_amount);
	COLOR = col;
}
