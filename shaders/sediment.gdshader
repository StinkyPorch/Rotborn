// The rock of the Fungal Caverns: walls, cliffs, boulders, tunnels.
// 2026-12-23: softer. The colour bands, dark seams and block joints melted into wide clouds of the same
// ochre, umber and sand; gentle relief; moss on top faces and rising from the floor with a soft edge.
// All in world space, so merged pieces line up and nothing needs UVs.
shader_type spatial;

#include "res://shaders/cavern_regions.gdshaderinc"

uniform sampler2D chisel : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;   // broken rock modelled in Blender (cavern_ground.py): slopes, occlusion, height
uniform float chisel_amount = 0.0;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 0.22;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;   // soft noises (textures/caverns/noises.png)
uniform float brightness = 0.85;
uniform vec3 moss_color : source_color = vec3(0.09, 0.15, 0.05);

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
	// grain from the rock texture, projected from the three axes
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	// wide, soft clouds of colour; no lines, no layers
	vec4 na = texture(noises, wp.zy / 43.0) * bw.x + texture(noises, wp.xz / 43.0) * bw.y + texture(noises, wp.xy / 43.0) * bw.z;
	vec4 nb = texture(noises, wp.yz / 13.0 + 0.3) * bw.x + texture(noises, wp.xz / 13.0 + 0.3) * bw.y + texture(noises, wp.yx / 13.0 + 0.3) * bw.z;
	vec3 col = mix(vec3(0.31, 0.235, 0.165), vec3(0.47, 0.37, 0.25), smoothstep(0.25, 0.75, na.r * 0.6 + nb.g * 0.4));
	col = mix(col, vec3(0.45, 0.29, 0.18), 0.5 * smoothstep(0.35, 0.8, na.g));   // rust
	col *= 0.88 + 0.24 * nb.b;
	col = mix(col, vec3(0.33, 0.33, 0.31), 0.45 * smoothstep(0.4, 0.75, na.g));
	col *= 0.88 + 0.24 * nb.b;
	vec3 tx = texture(detail, wp.zy * detail_scale).rgb;
	vec3 ty = texture(detail, wp.xz * detail_scale).rgb;
	vec3 tz = texture(detail, wp.xy * detail_scale).rgb;
	float lum = dot(tx * bw.x + ty * bw.y + tz * bw.z, vec3(0.333));
	col *= 0.66 + 0.68 * lum;
	vec4 reg = region_at(wp.xz);
	col *= mix(vec3(1.0), region_stone(reg), 0.8);
	if (chisel_amount > 0.0) {   // (2026-12-22)
		vec4 cx = texture(chisel, vec2(wp.z, -wp.y) / 13.0, 1.2);
		vec4 cy = texture(chisel, wp.xz / 13.0, 1.2);
		vec4 cz = texture(chisel, vec2(wp.x, -wp.y) / 13.0, 1.2);
		vec2 sx = cx.xy * 2.0 - 1.0;
		vec2 sy = cy.xy * 2.0 - 1.0;
		vec2 sz = cz.xy * 2.0 - 1.0;
		vec3 add = vec3(0.0, -sx.y, sx.x) * bw.x + vec3(sy.x, 0.0, sy.y) * bw.y + vec3(sz.x, -sz.y, 0.0) * bw.z;
		vec3 nn = normalize(wn + add * chisel_amount);
		NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
		vec4 ch = cx * bw.x + cy * bw.y + cz * bw.z;
		col *= mix(1.0, (0.5 + 0.5 * ch.z) * (0.75 + 0.5 * ch.w), 0.3);
	}

	// moss: on faces that point up, and creeping up the foot of every wall
	float up = smoothstep(0.5, 0.9, wn.y);
	// from the nearest floor (the tunnels are 6 m down), fading out softly
	float hi = min(abs(wp.y), abs(wp.y + 6.0));
	float patchy = na.b * 0.5 + nb.r * 0.5;
	float foot = smoothstep(0.0, 0.42, patchy + 0.3 - hi * 0.28) * (1.0 - smoothstep(1.8, 3.6, hi)) * step(wn.y, 0.62);
	float moss = clamp(max(up * smoothstep(0.3, 0.6, patchy + 0.1), foot * 0.5), 0.0, 1.0);
	col = mix(col * brightness, moss_color * region_moss(reg) * (0.7 + 0.6 * lum), moss);

	// 2026-12-23: a breath of the area's light in
	// the dark, so walls in shadow keep their shape
	vec3 crack = mix(vec3(1.0), COLOR.rgb, 0.4);   // (cracks and undercuts of the Blender rocks, softly)
	vec3 rg = region_glow(reg);
	EMISSION = (rg * 0.6 + 0.4) * col * crack * (0.06 + 0.10 * smoothstep(0.1, 0.9, -wn.y));   // (undersides a little more, or they turn black)

	ALBEDO = col * crack;
	// damp near the floor, dry and chalky up high
	ROUGHNESS = mix(mix(0.62, 0.92, smoothstep(0.0, 3.0, wp.y)), 1.0, moss);
}
