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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// grain from the rock texture, projected from the three axes
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw = max(bw / (bw.x + bw.y + bw.z) - 0.02, 0.0);
	bw /= bw.x + bw.y + bw.z;
	// only the sides that show here are read (240 fps: most rock faces one way, so a third of the reads);
	// with the slopes worked out beforehand, because they aren't known inside an if
	vec3 dx = dFdx(wp);
	vec3 dy = dFdy(wp);
	vec4 na = vec4(0.0);
	vec4 nb = vec4(0.0);
	vec3 td = vec3(0.0);
	vec4 ch = vec4(0.0);
	vec3 add = vec3(0.0);
	const float SOFT = 2.2974 / 13.0;   // the chisel's texture, a little blurred (was a bias of 1.2)
	if (bw.x > 0.0) {
		na += textureGrad(noises, wp.zy / 43.0, dx.zy / 43.0, dy.zy / 43.0) * bw.x;
		nb += textureGrad(noises, wp.yz / 13.0 + 0.3, dx.yz / 13.0, dy.yz / 13.0) * bw.x;
		td += textureGrad(detail, wp.zy * detail_scale, dx.zy * detail_scale, dy.zy * detail_scale).rgb * bw.x;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, vec2(wp.z, -wp.y) / 13.0, vec2(dx.z, -dx.y) * SOFT, vec2(dy.z, -dy.y) * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(0.0, -s.y, s.x) * bw.x;
			ch += c * bw.x;
		}
	}
	if (bw.y > 0.0) {
		na += textureGrad(noises, wp.xz / 43.0, dx.xz / 43.0, dy.xz / 43.0) * bw.y;
		nb += textureGrad(noises, wp.xz / 13.0 + 0.3, dx.xz / 13.0, dy.xz / 13.0) * bw.y;
		td += textureGrad(detail, wp.xz * detail_scale, dx.xz * detail_scale, dy.xz * detail_scale).rgb * bw.y;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, wp.xz / 13.0, dx.xz * SOFT, dy.xz * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(s.x, 0.0, s.y) * bw.y;
			ch += c * bw.y;
		}
	}
	if (bw.z > 0.0) {
		na += textureGrad(noises, wp.xy / 43.0, dx.xy / 43.0, dy.xy / 43.0) * bw.z;
		nb += textureGrad(noises, wp.yx / 13.0 + 0.3, dx.yx / 13.0, dy.yx / 13.0) * bw.z;
		td += textureGrad(detail, wp.xy * detail_scale, dx.xy * detail_scale, dy.xy * detail_scale).rgb * bw.z;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, vec2(wp.x, -wp.y) / 13.0, vec2(dx.x, -dx.y) * SOFT, vec2(dy.x, -dy.y) * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(s.x, -s.y, 0.0) * bw.z;
			ch += c * bw.z;
		}
	}
	// wide, soft clouds of colour; no lines, no layers
	vec3 col = mix(vec3(0.31, 0.235, 0.165), vec3(0.47, 0.37, 0.25), smoothstep(0.25, 0.75, na.r * 0.6 + nb.g * 0.4));
	col = mix(col, vec3(0.45, 0.29, 0.18), 0.5 * smoothstep(0.35, 0.8, na.g));   // rust
	col *= 0.88 + 0.24 * nb.b;
	col = mix(col, vec3(0.33, 0.33, 0.31), 0.45 * smoothstep(0.4, 0.75, na.g));
	col *= 0.88 + 0.24 * nb.b;
	float lum = dot(td, vec3(0.333));
	col *= 0.66 + 0.68 * lum;
	vec4 reg = region_at(wp.xz);
	col *= mix(vec3(1.0), region_stone(reg), 0.8);
	if (chisel_amount > 0.0) {   // (2026-12-22)
		vec3 nn = normalize(wn + add * chisel_amount);
		NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
		col *= mix(1.0, (0.5 + 0.5 * ch.z) * (0.75 + 0.5 * ch.w), 0.3);
	}

	// moss: on faces that point up, and creeping up the foot of every wall
	float up = smoothstep(0.5, 0.9, wn.y);
	// from the nearest floor (the tunnels are 8.5 m down), fading out softly
	float hi = min(abs(wp.y), abs(wp.y + 8.5));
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
