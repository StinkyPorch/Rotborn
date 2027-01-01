// Fungus in the ring's caves and the tunnels' gates: red is the cap's shade, green its gills (they glow), blue the stem
// (ring_caves.py, tunnel_gate.py). Caps are leathery: darker in the middle, rings of growth, a pale edge, freckles.
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.5, 0.8, 0.25);
uniform bool many = false;   // true: every one its own colour (MultiMesh custom data, mycelium.gd)
varying flat vec3 own;
varying vec3 at;
varying float up;
float hash(vec3 p) { uvec3 q = uvec3(ivec3(floor(p + 0.5)) + 32768); uint h = q.x * 1597334677u ^ q.y * 3812015801u ^ q.z * 2798796415u; h = (h ^ (h >> 15u)) * 2246822519u; h ^= h >> 13u; return float(h & 65535u) / 65535.0; }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { at = VERTEX; up = NORMAL.y; own = many ? INSTANCE_CUSTOM.rgb : tint; if (many) { at += MODEL_MATRIX[3].xyz; } }
void fragment() {
	// right in front of the camera it thins out instead of filling the screen (2027-01-01)
	if (many && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > smoothstep(0.7, 2.0, -VERTEX.z)) { discard; }
	vec3 tint_ = own;
	float n = noise(at * 2.3);
	float edge = smoothstep(0.90, 0.30, up + (n - 0.5) * 0.25);   // 0 on top of the cap, 1 towards its rim
	float ring = 0.5 + 0.5 * sin(up * 26.0 + n * 5.0);
	vec3 deep = tint_ * tint_ * 0.55 + vec3(0.03, 0.022, 0.018);
	vec3 rim = mix(tint_, vec3(0.93, 0.86, 0.68), 0.45);
	vec3 cap = mix(deep, mix(tint_ * 0.75, rim, smoothstep(0.55, 1.0, edge)), edge) * (0.72 + 0.13 * ring * edge + 0.3 * n);
	cap = mix(cap, rim, smoothstep(0.80, 0.90, noise(at * 9.0)) * 0.45);
	cap *= COLOR.r * 0.72;
	vec3 gill = mix(tint_, vec3(1.0, 0.92, 0.75), 0.45) * COLOR.g;
	ALBEDO = cap + gill * 0.20 + vec3(0.58, 0.52, 0.40) * COLOR.b * 0.6;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = gill * (0.07 + 0.30 * smoothstep(0.85, 0.98, COLOR.a)) + tint_ * (0.02 + 0.10 * f + 0.06 * edge) * COLOR.r;
	ROUGHNESS = 0.68;
	SPECULAR = 0.3;
}
