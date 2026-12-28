// Cave crystals, cut like gems (2026-12-28). Every face is flat and has its own brightness, with a thin bright line
// along its edges; inside it broken faces slide past as you walk by, and a soft light glides over the outside.
// All of it is worked out here, no picture: as sharp at arm's length as from across the map.
// Mesh colours (tools/blender/cavern_crystals.py): red = height (0 foot, 1 tip), green = how far from the edge
// of its face, blue = a number of its own for each face. They survive mesh merging.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 1.0);
uniform float glow = 1.0;
uniform bool packed = false;   // merged meshes: the tint comes from UV2 (Gfx.pack_info)

varying vec3 wp;
varying vec3 wn;
varying flat vec3 v_tint;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 unpack_tint(float v) {   // Gfx.pack: 0xRRGGBB as a number
	uint q = uint(v);   // (exact: adding 0.5 rounds up at this size and turned blue black)
	return vec3(float((q >> 16u) & 255u), float((q >> 8u) & 255u), float(q & 255u)) / 255.0;
}
void vertex() {
	v_tint = packed ? to_linear(unpack_tint(UV2.x)) : tint;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.547);
}
// Sheets of different brightness across d, sharp but never jagged
float sheets(vec3 p, vec3 d, float f) {
	float x = dot(p, d) * f;
	float w = clamp(fwidth(x) * 1.2, 0.001, 1.0);
	float i = floor(x);
	float v = mix(hash(i), hash(i + 1.0), smoothstep(1.0 - w, 1.0, x - i));
	return mix(v, 0.5, smoothstep(0.35, 1.0, w));   // (far off: an even tone, no shimmer)
}

void fragment() {
	float h = COLOR.r;
	float own = COLOR.b;
	vec3 n = normalize(wn);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float grey = dot(v_tint, vec3(0.3, 0.55, 0.15));
	vec3 c = pow(mix(vec3(grey), v_tint, 0.95), vec3(1.55)) + 0.012;   // (never one pure colour: that has no light and shade)
	vec3 pale = mix(c, vec3(1.0), 0.38);
	vec3 col = mix(c * 0.55, mix(c, vec3(1.0), 0.10), smoothstep(0.0, 1.0, h));   // deep at the foot, clear at the tip
	// each face catches the light its own way
	float face = clamp(dot(n, normalize(vec3(0.45, 0.72, 0.53))) * 0.5 + 0.5, 0.0, 1.0);
	face = mix(face * face, own, 0.35);
	// what is broken inside it
	vec3 in_dir = refract(-v, n, 0.66);
	vec3 a = wp + in_dir * 0.30;
	vec3 b = wp + in_dir * 0.85 + own * 3.0;
	float in_a = sheets(a, normalize(vec3(0.75, 0.42, 0.50)), 2.6) * sheets(a, normalize(vec3(-0.55, 0.60, 0.58)), 1.9);
	float in_b = sheets(b, normalize(vec3(0.30, 0.85, -0.42)), 1.5) * sheets(b, normalize(vec3(-0.80, 0.25, -0.55)), 2.2);
	float deep = in_a * 0.65 + in_b * 0.55;
	// a window's worth of light sliding over the outside
	vec3 r = reflect(-v, n);
	float sheen = smoothstep(0.50, 0.62, r.y + 0.25 * r.x) * (1.0 - smoothstep(0.78, 0.86, r.y + 0.25 * r.x));
	float fres = pow(1.0 - ndv, 3.0);
	// the cut edges
	float w = max(fwidth(COLOR.g) * 1.4, 0.0001);
	float line = (1.0 - smoothstep(0.0, w + 0.010, COLOR.g)) * mix(1.0, 0.15, smoothstep(0.05, 0.4, w));
	float foot = smoothstep(0.0, 0.16, h);

	ALBEDO = col * (0.10 + 0.22 * face);
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.8;
	vec3 e = col * (0.05 + 0.62 * face * face + 1.7 * deep * deep + 0.22 * h * h);
	e += pale * (0.42 * line + 0.16 * sheen + 0.20 * fres);
	e += pale * 0.28 * smoothstep(0.84, 1.0, h);
	EMISSION = glow * e * mix(0.28, 1.0, foot);
}
