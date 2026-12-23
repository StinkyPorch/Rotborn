// Cavern floor: wet river cobbles with moss in the gaps (2026-12-18). Colors come from DungeonTheme.
shader_type spatial;

uniform vec3 color_a : source_color = vec3(0.36, 0.34, 0.31);
uniform vec3 color_b : source_color = vec3(0.26, 0.25, 0.23);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform vec3 glow_color_b : source_color = vec3(0.0);   // second moss color
uniform float tile_size = 0.8;

varying vec3 world_pos;

// Whole-number hash. The usual fract(sin(x) * 43758.5) one rounds differently from cell to cell on
// some graphics cards, which cut stones in half along straight lines.
float hash21(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p * 10.0)) + 1000000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	return float(q.x & 0xFFFFFFu) / 16777216.0;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Nearest cell for round cobbles: xy = this pixel's offset from the stone's center,
// z = distance to the nearest gap, w = a random number for the stone
vec4 cobble(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 r1 = vec2(0.0);
	vec2 c1 = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			// jitter kept away from the cell borders, so stones come out evenly sized and round
			vec2 o = 0.2 + 0.6 * vec2(hash21(n + g), hash21(n + g + 17.3));
			vec2 r = g + o - f;
			float d = length(r);
			if (d < d1) { d2 = d1; d1 = d; r1 = r; c1 = n + g; } else if (d < d2) { d2 = d; }
		}
	}
	return vec4(-r1, d2 - d1, hash21(c1 + 3.1));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / tile_size;
	float grain = fbm(world_pos.xz * 1.7);
	vec3 col;
	float rough = 0.9;
	vec3 emit = vec3(0.0);

	// Rounded wet river stones, moss packed into the gaps and creeping over in patches
	vec4 c = cobble(p);
	float d1 = length(c.xy);
	// round each cell off: the cell edge and a circle around its center both cut the stone
	float rad = 0.58 + 0.1 * fract(c.w * 5.1);
	float inner = min(c.z * 0.5, rad - d1);
	float stone = smoothstep(0.012, 0.055, inner);
	float dome = sqrt(clamp(inner / 0.22, 0.0, 1.0));
	// stone colors: warm greys, sandy browns and the odd blue-grey river stone
	vec3 sc = mix(color_b, color_a, c.w);
	sc = mix(sc, sc * vec3(0.82, 0.92, 1.1), step(0.8, fract(c.w * 7.3)));
	sc = mix(sc, sc * vec3(1.14, 1.0, 0.78), step(0.7, fract(c.w * 3.7)));
	col = sc * (0.8 + 0.4 * grain) * (0.68 + 0.42 * dome);
	// moss: in every gap, and in patches that spill over the stones
	float patch = smoothstep(0.58, 0.8, fbm(p * 0.22 + 4.0));
	float moss = max(1.0 - stone, patch * (1.0 - dome * 0.7));
	vec3 moss_col = mix(vec3(0.045, 0.07, 0.03), vec3(0.11, 0.15, 0.05), fbm(p * 2.3));
	col = mix(col, moss_col, clamp(moss, 0.0, 1.0));
	// puddles: still water lying between the stones, dark and glassy
	float wet = smoothstep(0.66, 0.74, fbm(p * 0.08 + 7.0));
	col *= 1.0 - wet * 0.35;
	rough = mix(mix(0.36, 0.66, grain), 0.95, moss);   // the stones look damp
	rough = mix(rough, 0.06, wet);
	// faint glowing spores deep in some of the gaps
	float glow_mask = smoothstep(0.68, 0.85, fbm(p * 0.3 + 40.0)) * (1.0 - smoothstep(0.0, 0.05, inner));
	vec3 mc = mix(glow_color, glow_color_b, smoothstep(0.35, 0.65, fbm(p * 0.25 + 40.0)));
	emit = mc * glow_mask * 0.18 * (0.6 + 0.4 * sin(TIME * 0.8 + c.w * 12.0));
	// bend the normal over each dome, so the stones catch light along their tops
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float tilt = 2.2 * (1.0 - wet) * (1.0 - smoothstep(0.6, 1.0, patch)) * smoothstep(0.5, 0.9, wn.y) * stone;
	vec2 slope = (c.xy / max(d1, 0.001)) * tilt * (1.0 - dome) * 0.6;
	wn = normalize(wn + vec3(slope.x, 0.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = emit;
}
