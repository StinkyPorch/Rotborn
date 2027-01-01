// The Watcher's lids (watcher.gd): thick, wrinkled, bark-like skin, lit from inside along the edge. UV.y is 0 at the top of the dome, 1 at its rim.
shader_type spatial;
render_mode cull_disabled;
uniform float power = 1.0;
uniform float mood = 0.0;
varying vec3 at;
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768); uint h = q.x * 1597334677u ^ q.y * 3812015801u; h = (h ^ (h >> 15u)) * 2246822519u; h ^= h >> 13u; return float(h & 65535u) / 65535.0; }
float noise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float folds(vec3 p) { return 0.5 + 0.5 * sin(p.y * 17.0 + 3.0 * noise(p.xz * 2.2) + 1.6 * noise(p.xz * 6.0)); }
void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * (folds(VERTEX) - 0.5) * 0.07 * smoothstep(0.05, 0.3, UV.y) * smoothstep(1.02, 0.86, UV.y);
}
void fragment() {
	float f = folds(at);
	float fine = noise(vec2(atan(at.z, at.x) * 9.0, at.y * 20.0));
	vec3 c = mix(vec3(0.085, 0.060, 0.062), vec3(0.20, 0.135, 0.115), f * 0.65 + fine * 0.35);
	c = mix(c, vec3(0.12, 0.17, 0.10), smoothstep(0.45, 0.15, UV.y) * 0.6 * noise(at.xz * 3.0));   // moss on top
	float rim = smoothstep(0.90, 1.0, UV.y);
	c = mix(c, vec3(0.34, 0.11, 0.06), rim);
	ALBEDO = c;
	EMISSION = mix(vec3(1.0, 0.34, 0.06), vec3(1.0, 0.08, 0.03), mood) * rim * rim * 0.8 * power + c * vec3(0.10, 0.20, 0.22);
	ROUGHNESS = mix(0.85, 0.35, rim);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
