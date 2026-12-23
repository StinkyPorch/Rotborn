// Worked stone for the ruins (the altar's pillars and dais, the buried temple), 2026-12-18.
// Pale weathered stone laid in courses: mortar joints on the walls, grain from the rock
// texture (used as grey only, it is green-tinted), moss creeping up from the ground, over
// every top face and in patches. World space, so merged pieces line up and nothing needs UVs.
shader_type spatial;

uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color = vec3(0.6, 0.56, 0.49);
uniform vec3 moss_color : source_color = vec3(0.16, 0.25, 0.07);
uniform vec2 block = vec2(0.95, 0.48);   // block length and course height (m)

varying vec3 wp;
varying vec3 wn;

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
float hash21(vec2 p) { return float(hash_u2(p).x & 0xFFFFFFu) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) { v += vnoise(p) * a; p *= 2.07; a *= 0.5; }
	return v;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 tx = texture(detail, wp.zy * 0.45).rgb;
	vec3 ty = texture(detail, wp.xz * 0.45).rgb;
	vec3 tz = texture(detail, wp.xy * 0.45).rgb;
	float lum = dot(tx * bw.x + ty * bw.y + tz * bw.z, vec3(0.333));

	// masonry courses on the side faces: run along whichever horizontal axis the face spans
	float side = 1.0 - bw.y;
	float u = (abs(wn.x) > abs(wn.z) ? wp.z : wp.x) / block.x;
	float v = wp.y / block.y;
	float row = floor(v);
	u += fract(row * 0.5) * 1.0 + hash21(vec2(row, 3.0)) * 0.3;   // stagger the joints
	vec2 cell = vec2(floor(u), row);
	vec2 f = vec2(fract(u), fract(v));
	float joint = 1.0 - smoothstep(0.0, 0.085, min(min(f.x, 1.0 - f.x) * block.x, min(f.y, 1.0 - f.y) * block.y));
	float worn = smoothstep(0.35, 0.65, fbm(vec2(wp.x + wp.z, wp.y) * 0.45 + 3.0));   // (2026-12-23: whole stretches worn smooth, joints soft)
	joint *= 0.35 + 0.65 * worn;
	float tone = 0.95 + 0.08 * hash21(cell);   // each block a slightly different shade
	vec3 col = stone * mix(1.0, tone, side) * (0.55 + 0.75 * lum);
	col *= 1.0 - joint * side * 0.3;
	// weathering: darker streaks running down from the tops
	col *= 1.0 - 0.18 * smoothstep(0.5, 0.8, vnoise(vec2(wp.x * 1.3 + wp.z * 1.3, wp.y * 0.15)));

	// moss: top faces, the joints, a band at the foot and patches
	float n = fbm(wp.xz * 0.7 + wp.y * 0.4);
	float top = smoothstep(0.6, 0.9, wn.y) * smoothstep(0.35, 0.55, n);
	float foot = 1.0 - smoothstep(0.1, 0.6 + n * 1.4, min(abs(wp.y), abs(wp.y + 6.0)));   // from the nearest floor (the tunnels are 6 m down)
	float patch = smoothstep(0.62, 0.75, fbm(wp.xy * 0.9 + wp.zy * 0.9 + 11.0));
	float moss = clamp(max(max(top, foot * 0.9), max(patch, joint * side * 0.25)), 0.0, 1.0);
	col = mix(col, moss_color * (0.7 + 0.6 * lum), moss);

	ALBEDO = col * COLOR.rgb;   // (vertex color: joints and flutes of the Blender ruins, white on plain shapes)
	ROUGHNESS = mix(0.82, 1.0, moss);
}
