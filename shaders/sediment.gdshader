// Layered sediment rock for walls, cliffs and boulders (Fungal Caverns, 2026-12-18).
// Bands of ochre, umber and sand that wave and tilt, thin dark seams between them, fine
// laminations inside each band, rock texture for grain, moss on top faces and near the floor.
// All in world space, so merged pieces line up and nothing needs UVs.
shader_type spatial;

#include "res://shaders/cavern_regions.gdshaderinc"

uniform sampler2D chisel : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;   // broken rock modelled in Blender (cavern_ground.py): slopes, occlusion, height
uniform float chisel_amount = 0.0;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 0.22;
uniform float band_h = 1.1;        // average band thickness (m)
uniform float brightness = 0.85;
uniform vec3 moss_color : source_color = vec3(0.09, 0.15, 0.05);

varying vec3 wp;
varying vec3 wn;

float hash11(float x) { return fract(sin(x * 91.17) * 43758.5453); }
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

vec3 band_color(float id) {
	float h = hash11(id);
	vec3 c;
	if (h < 0.22) c = vec3(0.56, 0.38, 0.18);        // ochre
	else if (h < 0.44) c = vec3(0.34, 0.24, 0.15);   // umber
	else if (h < 0.62) c = vec3(0.6, 0.5, 0.36);     // sand
	else if (h < 0.8) c = vec3(0.47, 0.27, 0.16);    // rust
	else c = vec3(0.24, 0.19, 0.15);                 // dark shale
	return c * (0.9 + 0.2 * hash11(id + 7.0));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// the layers rise and fall slowly across the map and wobble a little up close
	// (2026-12-22: tilted and broken up more: long flat stripes read as wooden planks)
	float warp = (fbm(wp.xz * 0.025) - 0.5) * 9.0 + (vnoise(wp.xz * 0.35 + wp.y * 0.1) - 0.5) * 0.9;
	float b = (wp.y + warp) / band_h;
	float id = floor(b);
	float f = fract(b);
	vec3 col = mix(band_color(id), band_color(id + 1.0), smoothstep(0.55, 1.0, f) * 0.5);
	col = mix(col, vec3(0.36, 0.28, 0.21), 0.38);   // closer together, so the rock's shape reads before its stripes
	float lam = 0.5 + 0.5 * sin(b * 31.4 + vnoise(wp.xz * 0.8) * 3.0);   // fine laminations
	col *= 0.95 + 0.07 * lam;
	col *= 0.72 + 0.56 * vnoise(vec2((wp.x + wp.z) * 1.1, wp.y * 0.16) + 5.0);   // water stains running down
	float seam = 1.0 - smoothstep(0.0, 0.06, min(f, 1.0 - f));
	col *= 1.0 - seam * 0.45 * smoothstep(0.35, 0.6, vnoise(vec2((wp.x - wp.z) * 0.5, id * 3.7)));   // broken seams

	// grain from the rock texture, projected from the three axes
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 tx = texture(detail, wp.zy * detail_scale).rgb;
	vec3 ty = texture(detail, wp.xz * detail_scale).rgb;
	vec3 tz = texture(detail, wp.xy * detail_scale).rgb;
	float lum = dot(tx * bw.x + ty * bw.y + tz * bw.z, vec3(0.333));
	col *= 0.45 + 1.1 * lum;
	vec4 reg = region_at(wp.xz);
	col *= mix(vec3(1.0), region_stone(reg), 0.8);
	if (chisel_amount > 0.0) {   // (2026-12-22)
		vec4 cx = texture(chisel, vec2(wp.z, -wp.y) / 9.0);
		vec4 cy = texture(chisel, wp.xz / 9.0);
		vec4 cz = texture(chisel, vec2(wp.x, -wp.y) / 9.0);
		vec2 sx = cx.xy * 2.0 - 1.0;
		vec2 sy = cy.xy * 2.0 - 1.0;
		vec2 sz = cz.xy * 2.0 - 1.0;
		vec3 add = vec3(0.0, -sx.y, sx.x) * bw.x + vec3(sy.x, 0.0, sy.y) * bw.y + vec3(sz.x, -sz.y, 0.0) * bw.z;
		vec3 nn = normalize(wn + add * chisel_amount);
		NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
		vec4 ch = cx * bw.x + cy * bw.y + cz * bw.z;
		col *= mix(1.0, (0.5 + 0.5 * ch.z) * (0.75 + 0.5 * ch.w), 0.8);
	}

	// moss: on faces that point up, and creeping up the foot of every wall
	float up = smoothstep(0.55, 0.85, wn.y);
	// (2026-12-22: measured from the nearest floor, the ground or the tunnels' 6 m down: everything under
	// the ground used to be solid moss)
	float foot = (1.0 - smoothstep(0.0, 1.2 + fbm(wp.xz * 0.5) * 1.2, min(abs(wp.y), abs(wp.y + 6.0)))) * step(wn.y, 0.55);
	float moss = clamp(max(up * smoothstep(0.3, 0.6, fbm(wp.xz * 0.6)), foot * 0.8), 0.0, 1.0);
	col = mix(col * brightness, moss_color * region_moss(reg) * (0.7 + 0.6 * lum), moss);

	// 2026-12-23: a breath of the area's light in
	// the dark, so walls in shadow keep their shape
	vec3 rg = region_glow(reg);
	EMISSION = (rg * 0.6 + 0.4) * col * COLOR.rgb * 0.045;

	ALBEDO = col * COLOR.rgb;   // (vertex color: cracks and undercuts of the Blender rocks, white on plain boxes)
	// damp near the floor, dry and chalky up high
	ROUGHNESS = mix(mix(0.62, 0.92, smoothstep(0.0, 3.0, wp.y)), 1.0, moss);
}
