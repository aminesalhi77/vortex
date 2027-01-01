shader_type canvas_item;

// Improved cloud shader — multi-layer billowing clouds with noise
uniform float time_scale : hint_range(0.1, 5.0) = 1.0;
uniform float drift_x : hint_range(-2.0, 2.0) = -0.3;
uniform float drift_y : hint_range(-1.0, 1.0) = 0.2;
uniform float alpha : hint_range(0.0, 1.0) = 0.8;
uniform vec3 tint : source_color = vec3(0.95, 0.97, 1.0);

// Single-layer cloud noise function
float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
  vec2 uv = UV;

  // Cloud layers with billowing motion
  float total_alpha = 0.0;
  vec3 total_color = vec3(0.0);

  // Layer 1: thin high clouds (fast drift)
  float t1 = TIME * time_scale * 0.5;
  float n1 = hash(uv * 3.0 + vec2(t1 * 0.3, t1 * 0.2));
  vec2 offset1 = vec2(t1 * drift_x, t1 * drift_y) * (0.01 + n1 * 0.1);
  vec2 shifted1 = uv + offset1;
  vec4 tex1 = texture(TEXTURE, shifted1);
  float a1 = tex1.a * 0.5;
  vec3 col1 = tint * tex1.rgb;
  total_alpha += a1 * (1.0 - total_alpha);
  total_color += col1 * a1 * (1.0 - total_alpha);

  // Layer 2: medium clouds
  float t2 = TIME * time_scale * 1.0;
  float n2 = hash(uv * 3.0 + vec2(t2 * 0.3, t2 * 0.2) * 2.0);
  vec2 offset2 = vec2(t2 * drift_x, t2 * drift_y) * (0.01 + n2 * 0.1);
  vec2 shifted2 = uv + offset2;
  vec4 tex2 = texture(TEXTURE, shifted2);
  float a2 = tex2.a * 0.7;
  vec3 col2 = tint * tex2.rgb;
  total_alpha += a2 * (1.0 - total_alpha);
  total_color += col2 * a2 * (1.0 - total_alpha);

  // Layer 3: dense low clouds (slow drift)
  float t3 = TIME * time_scale * 1.5;
  float n3 = hash(uv * 3.0 + vec2(t3 * 0.3, t3 * 0.2) * 3.0);
  vec2 offset3 = vec2(t3 * drift_x, t3 * drift_y) * (0.01 + n3 * 0.1);
  vec2 shifted3 = uv + offset3;
  vec4 tex3 = texture(TEXTURE, shifted3);
  float a3 = tex3.a * 0.9;
  vec3 col3 = tint * tex3.rgb;
  total_alpha += a3 * (1.0 - total_alpha);
  total_color += col3 * a3 * (1.0 - total_alpha);

  COLOR = vec4(total_color, total_alpha * alpha);
}