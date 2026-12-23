// Ground of the Fungal Caverns (2026-12-22). Three tiles modelled in Blender (tools/blender/cavern_ground.py):
// river cobbles, soil with moss, leaves and roots, and old broken paving on the paths. Soft noises say
// what lies where, and the higher surface wins at a border, so stones poke out of the soil.
shader_type spatial;
#include "res://shaders/cavern_regions.gdshaderinc"

uniform vec3 glow_color : source_color = vec3(0.1, 0.9, 0.8);   // (scenery.gd set_daylight: brighter at night)
uniform vec3 glow_color_b : source_color = vec3(0.0);
uniform vec2 altar = vec2(0.0, -20.0);
uniform sampler2D cobble_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flags_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flags_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	vec4 big = texture(noises, p / 97.0);
	vec4 mid = texture(noises, p / 31.0 + 0.37);
	vec4 reg = region_at(p);
	float edge = max(abs(p.x), abs(p.y));

	// old roads: from the altar to the middle and on, one across, a round square at both
	float wob = (mid.g - 0.5) * 7.0;
	float road = min(abs(p.x + wob) + step(p.y, altar.y) * 99.0, abs(p.y + wob));
	road = min(road, max(distance(p, altar) - 8.0, 0.0));
	road = min(road, max(length(p) - 5.0, 0.0));
	float upper = step(9.0, wp.y);   // the ring up top: a road running round it
	road = mix(road, abs(edge - 64.5 + wob * 0.5), upper);
	float w_flag = 1.0 - smoothstep(2.0, 4.6, road + (big.b - 0.5) * 5.0);
	w_flag = max(w_flag, reg.x * smoothstep(0.55, 0.68, big.a) * 0.9);
	float w_soil = smoothstep(0.44, 0.62, big.r + (mid.r - 0.5) * 0.5 + reg.y * 0.1 + reg.w * 0.06 - reg.z * 0.03
		+ smoothstep(48.0, 57.0, edge) * 0.3 * (1.0 - upper));
	w_flag *= 1.0 - 0.75 * smoothstep(0.55, 0.72, mid.b);   // paving swallowed here and there

	vec2 u1 = p / 6.0;
	vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 5.0;   // turned, so the tiles never line up
	vec2 u3 = p / 6.0;
	vec4 c1 = texture(cobble_c, u1);
	vec4 c2 = texture(soil_c, u2);
	vec4 c3 = texture(flags_c, u3);
	vec3 score = vec3(max(1.0 - w_soil - w_flag, 0.0), w_soil * (1.0 - w_flag), w_flag) * 1.5 + vec3(c1.a, c2.a, c3.a);
	float top = max(score.x, max(score.y, score.z)) - 0.14;
	vec3 b = max(score - top, 0.0);
	b /= b.x + b.y + b.z;

	// (only the grounds that show at this spot are read: 240 fps)
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec4 n = vec4(0.0);
	if (b.x > 0.0) {
		n += textureGrad(cobble_n, u1, dx / 6.0, dy / 6.0) * b.x;
	}
	if (b.y > 0.0) {
		vec4 n2 = textureGrad(soil_n, u2, TURN * dx / 5.0, TURN * dy / 5.0);
		n2.xy = (transpose(TURN) * (n2.xy - 0.5)) + 0.5;
		n += n2 * b.y;
	}
	if (b.z > 0.0) {
		n += textureGrad(flags_n, u3, dx / 6.0, dy / 6.0) * b.z;
	}
	vec3 col = c1.rgb * b.x + c2.rgb * b.y + c3.rgb * b.z;
	float high = c1.a * b.x + c2.a * b.y + c3.a * b.z;
	float moss = n.a;

	col *= mix(region_stone(reg), region_moss(reg), moss);
	col *= (1.05 + 0.65 * mid.a) * (1.0 + 0.35 * moss);           // light and dark patches
	float grime = smoothstep(0.5, 0.3, big.b);
	col *= 1.0 - 0.3 * grime;

	// puddles fill the low spots first
	float level = smoothstep(0.52, 0.72, mid.b + reg.w * 0.1) * 0.62;
	float wet = smoothstep(level + 0.05, level - 0.08, high) * step(0.01, level);
	float damp = smoothstep(0.35, 0.6, mid.b + reg.w * 0.12);
	col *= 1.0 - 0.42 * wet - 0.12 * damp;
	float rough = mix(mix(0.82, 0.6, damp), 0.95, moss);
	ROUGHNESS = mix(rough, 0.07, wet);
	SPECULAR = mix(0.35, 0.5, wet);

	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 slope = (n.xy - 0.5) * 2.0 * (1.0 - wet) * smoothstep(0.4, 0.9, wn.y);
	wn = normalize(wn + vec3(slope.x, 0.0, slope.y) * 1.25);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = col;
	AO = n.b;
	AO_LIGHT_AFFECT = 0.35;
	// tiny lights deep in the moss
	float spark = smoothstep(0.62, 0.8, texture(noises, p / 3.1).a) * smoothstep(0.5, 0.7, big.g);
	float lum = max(glow_color.r, max(glow_color.g, glow_color.b));
	EMISSION = region_glow(reg) * lum * moss * spark * 0.16 * (0.65 + 0.35 * sin(TIME * 0.8 + mid.r * 30.0));
}
