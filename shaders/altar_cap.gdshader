// The altar tower's great cap and the gills under it (2026-12-28): skin with fine fibres running
// to the rim, mottling and light bleeding through where the flesh is thin; gills that burn
// brightest by the stem and sink into shade between the blades.
shader_type spatial;

uniform vec3 glow : source_color = vec3(1.0, 0.4, 0.8);
uniform vec3 middle = vec3(0.0, 16.4, -20.0);   // middle of the cap's underside
uniform vec3 size = vec3(4.4, 2.0, 4.4);
uniform float gills = 0.0;

varying vec3 wp;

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

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 p = (wp - middle) / size;
	float r = length(p.xz);
	float turn = atan(p.z, p.x) / TAU + 0.5;
	float beat = 0.9 + 0.1 * sin(TIME * 1.1 - r * 2.5);
	float lum = max(dot(glow, vec3(0.2126, 0.7152, 0.0722)), 0.05);
	vec3 tint = glow * clamp(pow(0.3 / lum, 0.5), 0.6, 1.25);   // (green and yellow look far brighter than violet)
	if (gills > 0.5) {
		float roof = smoothstep(-0.075, -0.03, p.y);   // the flesh above the blades
		float hub = exp(-max(r - 0.2, 0.0) * 2.2);
		vec3 c = mix(tint, vec3(1.0), 0.25 * hub) * (0.4 + 1.25 * hub);
		c *= mix(1.0, 0.3, roof);
		c *= 0.88 + 0.24 * vnoise(vec2(r * 14.0, floor(turn * 44.0 + 0.5)));
		ALBEDO = glow * 0.2;
		ROUGHNESS = 0.9;
		EMISSION = c * beat;
	} else {
		float wide = 90.0;   // (whole numbers round the cap: no seam)
		float a = turn * wide;
		float fibre = mix(vnoise(vec2(a, r * 2.5)), vnoise(vec2(a * 2.0, r * 6.0 + 9.0)), 0.4);
		fibre = mix(0.5, fibre, smoothstep(0.08, 0.5, r));
		float mottle = vnoise(wp.xz * 0.9) * 0.6 + vnoise(wp.xz * 2.3 + 5.0) * 0.4;
		float rim = smoothstep(0.7, 1.0, r);
		vec3 deep = glow * glow * 0.3 + glow * 0.12;
		vec3 skin = mix(deep, glow * 0.62, clamp(0.15 + 0.5 * mottle + 0.35 * (fibre - 0.5), 0.0, 1.0));
		skin *= (0.55 + 0.9 * fibre) * mix(1.0, 0.7, smoothstep(0.55, 0.9, r));
		ALBEDO = skin;
		ROUGHNESS = 0.42 + 0.3 * fibre;
		SPECULAR = 0.4;
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION = tint * (0.03 + 0.4 * rim * rim * rim * (0.4 + 1.2 * fibre) + 0.1 * edge) * beat;
	}
}
