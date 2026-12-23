// Cave crystals: dark glassy body, each flat facet lit a little differently, crisp bright
// edges (fresnel), a glossy clear coat, and a glow that builds toward the tip.
// COLOR.r holds the height along the crystal (0 = base, 1 = tip) so it survives mesh merging.
// (2026-12-18: the body glowed so much that facets merged into one flat shape under bloom;
// now most of the light is on the edges and the tip, so the shape reads.)
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 1.0);
uniform float glow = 1.0;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;   // textures/caverns/noises.png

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

void fragment() {
	vec3 c = to_linear(v_tint);
	float h = COLOR.r;
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	// facet shading: a fixed "light" in view space picks out each flat face
	float facet = 0.12 + 0.88 * pow(clamp(dot(n, normalize(vec3(0.45, 0.75, 0.5))) * 0.5 + 0.5, 0.0, 1.0), 2.2);   // (2026-12-22: more contrast between faces)
	ALBEDO = c * 0.2 * facet;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	float core = (0.1 + 0.75 * h * h) * facet;
	float edge = smoothstep(0.35, 1.0, fres) * 1.9;
	float tip = smoothstep(0.88, 1.0, h) * 0.8;
	// inside the crystal (2026-12-23, was round blotches): fine growth lines along each face, and
	// cloudy wisps lying deeper, which slide against the facets as you move
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 fn = normalize(wn);
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), fn) + vec3(0.0001, 0.0, 0.0));
	vec3 deep = vw - fn * dot(vw, fn);
	float u = dot(wp, across);
	vec2 far = vec2(dot(wp - deep * 0.35, across), wp.y - deep.y * 0.35) + fn.xz * 3.7;
	float lines = texture(noises, vec2(u * 0.9 + fn.x * 2.0, wp.y * 0.035)).a;
	vec4 inner = texture(noises, far * vec2(0.16, 0.07));
	float wisp = smoothstep(0.42, 0.85, inner.g);
	ALBEDO *= 0.6 + 0.8 * lines;
	ROUGHNESS = 0.03 + 0.16 * lines;
	vec3 body = c * (core * (0.55 + 0.9 * lines) + edge + wisp * 0.28 * (0.35 + 0.65 * h));
	EMISSION = glow * (body + mix(c, vec3(1.0), 0.6) * tip);
	RIM = 0.45;
	RIM_TINT = 0.9;
}
