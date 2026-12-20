// Lava river surface (lava_river.gd, 2026-12-20). The ribbon's UV.x runs along the river in
// metres, UV.y across it (0..1). The middle is molten and glowing, crusted plates drift
// downstream on it, and the outer strip on each side is a cooled black crust bank with
// glowing cracks. The molten part ends at `core` (0..1 across from the middle).
shader_type spatial;

uniform vec3 hot_color : source_color = vec3(1.0, 0.36, 0.06);
uniform vec3 core_color : source_color = vec3(1.0, 0.78, 0.3);
uniform vec3 crust_color : source_color = vec3(0.05, 0.025, 0.02);
uniform float glow = 2.4;          // emission strength of the molten part
uniform float flow = 0.55;         // metres per second downstream
uniform float core = 0.77;         // where the molten channel ends and the bank starts (0..1)
uniform float width = 6.0;         // full width of the ribbon in metres (so noise isn't stretched)

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += vnoise(p) * a;
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	float t = TIME;
	float across = abs(UV.y - 0.5) * 2.0;            // 0 in the middle, 1 at the outer edge
	vec2 p = vec2(UV.x, (UV.y - 0.5) * width);
	// the middle flows fastest, the edges drag behind
	float speed = flow * (1.0 - 0.6 * across * across);
	vec2 q = p - vec2(t * speed, 0.0);
	float warp = fbm(q * 0.35 + vec2(0.0, t * 0.05));
	float plates = fbm(q * 0.55 + warp * 1.6);
	float heat_n = fbm(q * 1.4 - vec2(t * 0.2, 0.0) + warp);
	// cooled plates riding the flow, thicker towards the banks
	float edge = smoothstep(core - 0.25, core + 0.02, across + (heat_n - 0.5) * 0.18);
	float crust = clamp(smoothstep(0.52, 0.68, plates) * 0.85 + edge, 0.0, 1.0);
	// glowing cracks in the crust and in the banks
	float cracks = 1.0 - smoothstep(0.0, 0.06, abs(fbm(p * 0.9 + 3.7) - 0.5));
	float bank = smoothstep(core, core + 0.06, across);
	float molten = 1.0 - crust;
	float pulse = 0.85 + 0.15 * sin(t * 1.7 + UV.x * 0.4);
	vec3 lava = mix(hot_color, core_color, smoothstep(0.45, 0.85, heat_n) * (1.0 - across));
	vec3 emit = lava * molten * glow * pulse;
	emit += hot_color * cracks * (1.0 - bank * 0.6) * crust * 0.9 * (1.0 - smoothstep(0.9, 1.0, across));
	ALBEDO = mix(hot_color * 0.2, crust_color, crust);
	ROUGHNESS = mix(0.35, 0.95, crust);
	SPECULAR = 0.3;
	EMISSION = emit;
}
