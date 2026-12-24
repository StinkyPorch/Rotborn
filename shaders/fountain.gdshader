// The mushroom fountain's water (fountain.gd). fall 0: the pool, rings running out from the falls and foam
// where they land and along the edge. fall 1: a sheet of falling water (a tube without ends).
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform bool fall = false;
uniform float radius = 8.3;
uniform float base = 3.2;   // where the lowest sheet lands

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float cell(vec2 p) {   // (whole numbers: fract(sin()) leaves seams on some cards, see floor.gdshader)
	uvec2 q = uvec2(ivec2(floor(p)) + 100000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	return float((q.x ^ (q.x >> 16u)) & 0xFFFFu) / 65535.0;
}
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell(i), cell(i + vec2(1, 0)), f.x), mix(cell(i + vec2(0, 1)), cell(i + vec2(1, 1)), f.x), f.y);
}
float ring(float a, float n, float y) {   // soft noise round a tube, without a seam
	float x = (a / 6.2831853 + 0.5) * n;
	vec2 i = vec2(floor(x), floor(y));
	vec2 f = vec2(fract(x), fract(y));
	f = f * f * (3.0 - 2.0 * f);
	float x1 = mod(i.x + 1.0, n);
	return mix(mix(cell(i), cell(vec2(x1, i.y)), f.x), mix(cell(vec2(i.x, i.y + 1.0)), cell(vec2(x1, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	SPECULAR = 0.6;
	if (fall) {
		float a = atan(lp.z, lp.x);
		float k = smoothstep(0.35, 0.8, ring(a, 88.0, lp.y * 1.2 + TIME * 4.5) * 0.6 + ring(a, 195.0, lp.y * 2.0 + TIME * 6.5) * 0.5);
		ALBEDO = vec3(0.5, 0.95, 0.9);
		EMISSION = vec3(0.25, 0.75, 0.7) * (0.15 + 0.5 * k);
		ALPHA = clamp(0.10 + k * 0.6, 0.0, 0.75);
		ROUGHNESS = 0.2;
	} else {
		vec2 p = lp.xz;
		float m = length(p);
		float r = m / radius;
		float waves = sin(m * 4.5 - TIME * 5.0 + soft(p * 0.8) * 3.0);
		float n = soft(p * 1.6 + vec2(TIME * 0.3, -TIME * 0.25)) * 0.65 + soft(p * 4.1 - vec2(TIME * 0.4, 0.0)) * 0.35;
		float foam = smoothstep(0.5, 0.66, n) * (smoothstep(base + 1.5, base + 0.1, m) + 0.8 * smoothstep(0.94, 1.0, r));
		ALBEDO = mix(mix(vec3(0.02, 0.32, 0.33), vec3(0.01, 0.13, 0.2), r), vec3(0.85, 1.0, 0.95), foam * 0.65);
		EMISSION = vec3(0.02, 0.2, 0.2) * (1.1 - r) + vec3(0.4, 0.85, 0.78) * smoothstep(0.72, 1.0, waves) * 0.24 * (1.05 - r) + vec3(0.3, 0.45, 0.42) * foam * 0.15;
		ROUGHNESS = 0.1 + foam * 0.5;
	}
}
