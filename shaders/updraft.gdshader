// The column of air over an updraft vent (map_rides.gd): streaks rising, soft at the sides, gone at the top.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.45, 0.9, 1.0);
uniform float power = 0.0;   // 0 resting .. 1 blowing

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {   // repeats every 12 across, so the column has no seam
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x1 = mod(i.x + 1.0, 12.0);
	i.x = mod(i.x, 12.0);
	return mix(mix(hash(i), hash(vec2(x1, i.y)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}
void fragment() {
	float up = 1.0 - UV.y;
	float side = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float n = noise(vec2(UV.x * 12.0, up * 3.0 - TIME * 2.6)) * 0.65 + noise(vec2(UV.x * 12.0 + up * 2.0, up * 7.0 - TIME * 4.2)) * 0.35;
	float streak = smoothstep(0.42, 0.85, n);
	float fade = smoothstep(0.0, 0.06, up) * pow(1.0 - up, 1.3);
	ALBEDO = mix(tint, vec3(1.0), streak * 0.35);
	ALPHA = clamp((0.10 + 0.55 * streak) * side * fade * power, 0.0, 1.0);
}
