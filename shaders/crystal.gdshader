// Cave crystals: dark glassy body, each flat facet lit a little differently, crisp bright
// edges (fresnel), a glossy clear coat, and a glow that builds toward the tip.
// COLOR.r holds the height along the crystal (0 = base, 1 = tip) so it survives mesh merging.
// (2026-12-18: the body glowed so much that facets merged into one flat shape under bloom;
// now most of the light is on the edges and the tip, so the shape reads.)
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.4, 0.8, 1.0);
uniform float glow = 1.0;

varying vec3 wp;

float hash31(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 c = to_linear(tint);
	float h = COLOR.r;
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	// facet shading: a fixed "light" in view space picks out each flat face
	float facet = 0.45 + 0.55 * clamp(dot(n, normalize(vec3(0.45, 0.75, 0.5))), 0.0, 1.0);
	ALBEDO = c * 0.14 * (0.6 + 0.4 * facet);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	float core = (0.08 + 0.55 * h * h * h) * facet;
	float edge = smoothstep(0.35, 1.0, fres) * 1.9;
	float tip = smoothstep(0.88, 1.0, h) * 0.8;
	// inner shimmer: bright flecks "inside" the crystal, sampled a little behind the surface
	// along the view ray, so they slide against the facets as you move (2026-12-18)
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float fleck = smoothstep(0.72, 0.9, noise3(wp * 3.2 - vw * 0.35)) * (0.4 + 0.6 * h);
	EMISSION = c * glow * (core + edge + fleck * 0.7) + mix(c, vec3(1.0), 0.6) * glow * tip;
	RIM = 0.45;
	RIM_TINT = 0.9;
}
