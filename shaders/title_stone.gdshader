// The stone your hero stands on at the title (title_stage.gd): dark worked stone, moss creeping in from the edge,
// two rings and the signs between them glowing in the hero's colour.
shader_type spatial;
uniform vec3 tint : source_color = vec3(0.4, 1.0, 0.9);
uniform float wide = 1.3;
uniform float pulse = 0.0;
uniform vec3 feet[4];   // where the boots are: heel and toe of each
varying vec3 at;

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));   // (every layer turned, or the grid shows as straight edges)
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * n(p); p = TURN * p * 2.07 + 3.7; a *= 0.5; } return s * 1.03; }
float line(float x, float w) { float a = fwidth(x) + 0.0005; return 1.0 - smoothstep(w - a, w + a, abs(x)); }

void vertex() { at = VERTEX; }

void fragment() {
	float r = length(at.xz);
	float a = atan(at.x, at.z);
	float top = step(0.7, dot(normalize(cross(dFdy(at), dFdx(at))), vec3(0.0, 1.0, 0.0)) * 1.0);
	top = max(top, step(r, wide - 0.002) * step(0.0, at.y));
	float big = fbm(at.xz * 3.0 + at.y * 5.0);
	float fine = fbm(at.xz * 22.0 + at.y * 9.0);
	vec3 stone = mix(vec3(0.018, 0.024, 0.030), vec3(0.085, 0.090, 0.090), big * 0.6 + fine * 0.4);
	float crack = smoothstep(0.035, 0.0, abs(fbm(at.xz * 2.3 + 11.0) - 0.5)) * 0.7;
	stone *= 1.0 - crack * 0.75;
	float moss = smoothstep(0.50, 0.66, fbm(at.xz * 4.5 + 5.0) + smoothstep(wide * 0.72, wide, r) * 0.22);
	vec3 green = mix(vec3(0.012, 0.035, 0.008), vec3(0.075, 0.15, 0.022), fine);
	// two rings with signs between them: every sign is two or three strokes picked by its number
	float R1 = wide * 0.70, R2 = wide * 0.88;
	float ring = max(line(r - R1, 0.008), line(r - R2, 0.008));
	float cells = 22.0;
	float c = a / TAU * cells;
	float id = floor(c);
	vec2 q = vec2((fract(c) - 0.5) * TAU / cells * r, r - (R1 + R2) * 0.5);
	float s = (R2 - R1) * 0.30;
	float in_ = step(abs(q.y), s) * step(abs(q.x), s * 0.95);
	float k = floor(h(vec2(id, 3.0)) * 4.0);
	float g = line(q.x + (k == 1.0 ? s * 0.6 : 0.0), 0.007);
	g = max(g, k == 0.0 ? line(q.x - q.y, 0.007) : line(abs(q.x) + q.y - s * 0.35, 0.007));
	g = max(g, k > 1.5 ? line(q.y + s * 0.7, 0.007) : line(q.x + q.y, 0.007) * step(0.0, q.x));
	float rune = max(ring, g * in_) * top * (1.0 - moss * 0.75);
	float halo = (exp(-abs(r - R1) * 22.0) + exp(-abs(r - R2) * 22.0)) * top * 0.22;
	float beat = 0.8 + 0.2 * sin(TIME * 1.4 + a * 2.0) + pulse * 1.6;
	float shade = 1.0;
	for (int i = 0; i < 4; i += 2) {
		vec2 e = feet[i + 1].xz - feet[i].xz;
		vec2 o = at.xz - feet[i].xz;
		float d = length(o - e * clamp(dot(o, e) / max(dot(e, e), 0.0001), -0.3, 1.4));
		shade *= mix(1.0, smoothstep(0.02, 0.21, d), 0.85);
	}
	ALBEDO = mix(stone, green, moss) * shade;
	AO = shade;
	AO_LIGHT_AFFECT = 0.8;
	ROUGHNESS = mix(0.72, 0.95, moss);
	SPECULAR = 0.3;
	EMISSION = tint * (rune * 2.6 + halo * 1.5) * beat;
}
