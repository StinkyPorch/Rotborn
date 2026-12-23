// Frozen pool: glossy pale ice with a cold glow underneath, frosty edges and cracks.
shader_type spatial;

uniform vec3 ice_color : source_color = vec3(0.55, 0.8, 0.95);
uniform vec3 deep_color : source_color = vec3(0.05, 0.35, 0.5);
uniform float edge_radius = 8.0;

varying vec3 wpos;
varying vec3 lpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}

// Whole-number hash: the usual fract(sin(x) * 43758.5) rounds differently from cell to cell on some
// graphics cards and leaves straight seams in the pattern (same fix as floor.gdshader).
uvec2 hash_u2(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p * 10.0)) + 1000000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	return q ^ (q >> 16u);
}
vec2 hash2(vec2 p) { return vec2(hash_u2(p) & uvec2(0xFFFFFFu)) / 16777216.0; }

// distance to the nearest cell border (voronoi) = crack lines
float cracks(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void fragment() {
	vec2 p = wpos.xz;
	float rr = length(lpos.xz) / edge_radius;
	float c = 1.0 - smoothstep(0.0, 0.06, cracks(p * 0.45));
	float c2 = 1.0 - smoothstep(0.0, 0.04, cracks(p * 1.3 + 7.0));
	float frost = smoothstep(0.55, 1.0, rr);
	float shimmer = 0.5 + 0.5 * sin(p.x * 0.7 + p.y * 0.4 + TIME * 0.6);
	vec3 col = mix(deep_color, ice_color, 0.35 + 0.45 * frost);
	col = mix(col, vec3(0.9, 0.97, 1.0), c * 0.6 + c2 * 0.25);
	ALBEDO = col;
	ROUGHNESS = mix(0.04, 0.5, frost + c * 0.5);
	SPECULAR = 0.8;
	METALLIC = 0.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.05;
	EMISSION = deep_color * (0.35 + 0.15 * shimmer) * (1.0 - frost * 0.6) + vec3(0.6, 0.85, 1.0) * c * 0.25;
}
