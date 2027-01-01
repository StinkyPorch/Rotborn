// The heat round the Watcher's eye: low flames that lick up off the ball. A quad that always faces you.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float power = 1.0;
uniform float mood = 0.0;
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768); uint h = q.x * 1597334677u ^ q.y * 3812015801u; h = (h ^ (h >> 15u)) * 2246822519u; h ^= h >> 13u; return float(h & 65535u) / 65535.0; }
float noise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0) * 2.0;   // 1 = the ball's edge
	float up = smoothstep(-0.9, 1.2, p.y);
	float r = length(p * vec2(1.0, mix(1.0, 0.72, up)));
	float n = noise(vec2(p.x * 3.2, p.y * 2.0 - TIME * 1.7)) * 0.65 + 0.35 * noise(vec2(p.x * 7.0, p.y * 4.5 - TIME * 3.1));
	float flame = smoothstep(0.0, 0.5, n * (0.45 + up * 0.75) - (r - 0.98) * 0.95) * smoothstep(0.80, 1.05, r);
	float halo = exp(-max(0.0, r - 0.9) * 3.2) * 0.30;
	float edge = smoothstep(2.0, 1.4, length(p));
	vec3 c = mix(mix(vec3(1.0, 0.20, 0.02), vec3(1.0, 0.46, 0.08), flame), mix(vec3(1.0, 0.05, 0.02), vec3(1.0, 0.30, 0.12), flame), mood);
	ALBEDO = c * 1.25;
	ALPHA = clamp(flame * 0.72 + halo, 0.0, 1.0) * edge * clamp(power, 0.0, 1.0);
}
