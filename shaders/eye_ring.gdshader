// The ground round the Watcher: torn open in a rough ring, with cracks running in to its roots. Embers glow in them, brighter when you can
// afford something, and light runs in to the tower. A flat square on the floor, 1 unit = 1 m from its middle.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float glow = 0.3;      // 0 cold, 1 you can buy
uniform float pulse = -1.0;    // 0 at the ring .. 1 at the tower
uniform float mood = 0.0;
uniform float radius = 6.5;
varying vec2 at;
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768); uint h = q.x * 1597334677u ^ q.y * 3812015801u; h = (h ^ (h >> 15u)) * 2246822519u; h ^= h >> 13u; return float(h & 65535u) / 65535.0; }
float noise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
vec2 cell(vec2 p) { return vec2(hash(p), hash(p + 173.0)) * 0.8 + 0.1; }
float cracks(vec2 p) {   // distance to the nearest edge between two stones
	vec2 g = floor(p); vec2 f = fract(p); vec2 best = vec2(0.0); float m = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 o = vec2(float(x), float(y)); vec2 d = o + cell(g + o) - f; float q = dot(d, d); if (q < m) { m = q; best = d; } }
	float e = 9.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) { vec2 o = vec2(float(x), float(y)); vec2 d = o + cell(g + o) - f; if (dot(d - best, d - best) > 0.0001) { e = min(e, dot(0.5 * (d + best), normalize(d - best))); } }
	return e;
}
void vertex() { at = VERTEX.xz; }
void fragment() {
	float r = length(at);
	vec2 d = at / max(r, 0.001);
	float wob = (noise(d * 3.1 + 5.0) - 0.5) * 0.55 + (noise(d * 11.0) - 0.5) * 0.22;
	float off = r - radius - wob;
	float thick = 0.03 + 0.10 * noise(d * 7.0 + 2.0);
	float torn = smoothstep(thick + 0.05, thick * 0.35, abs(off));
	vec2 q = at * 0.72 + (vec2(noise(at * 1.4), noise(at * 1.4 + 9.0)) - 0.5) * 0.5;
	float some = smoothstep(0.38, 0.62, noise(at * 0.45 + 3.0));   // not everywhere
	float inside = smoothstep(0.1, -0.5, off) * smoothstep(2.4, 3.2, r);
	float c = smoothstep(0.055, 0.012, cracks(q)) * inside * max(some, smoothstep(-1.5, -0.2, off) * 0.8);
	float line = max(torn, c);
	float in_ = clamp((radius - r) / (radius - 2.8), 0.0, 1.0);
	float run = pow(0.5 + 0.5 * sin(in_ * 9.0 - TIME * 2.2 + noise(d * 4.0) * 5.0), 3.0);
	float flash = pulse < 0.0 ? 0.0 : exp(-pow((in_ - pulse) * 7.0, 2.0));
	float hot = (0.14 + glow * (0.55 + 0.75 * run)) * (0.7 + 0.3 * noise(at * 4.0 + TIME * 0.3)) + flash * 2.2;
	float scorch = smoothstep(0.55, 0.0, abs(off)) * 0.45 + smoothstep(0.16, 0.0, cracks(q)) * inside * 0.30 + smoothstep(4.2, 2.6, r) * 0.4;
	vec3 ember = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.12, 0.04), mood);
	ALBEDO = mix(vec3(0.018, 0.016, 0.014), ember * (0.4 + hot * 1.5), line);
	ALPHA = clamp(max(line * 0.95, scorch), 0.0, 1.0) * smoothstep(8.0, 7.2, r);
}
