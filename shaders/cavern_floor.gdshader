// Ground of the Fungal Caverns (2026-12-30, picked by the user): calm moss lawns, and big worn stones along the old
// roads. Two tiles from tools/blender/floor_tiles.py; the higher one wins at a border, so stones poke out of the moss.
shader_type spatial;
#include "res://shaders/cavern_regions.gdshaderinc"

uniform vec3 glow_color : source_color = vec3(0.1, 0.9, 0.8);   // (scenery.gd set_daylight: brighter at night)
uniform vec3 glow_color_b : source_color = vec3(0.0);
uniform vec2 altar = vec2(0.0, -20.0);
uniform sampler2D lawn_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_n : filter_linear_mipmap_anisotropic, repeat_enable;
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
	float w = smoothstep(4.6, 2.2, road + (big.b - 0.5) * 3.0);
	w = max(w, reg.x * smoothstep(0.58, 0.70, big.a) * 0.9);   // (the Old Ruins were paved here and there)

	vec2 u1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 7.0;   // turned, so the tiles never line up
	vec2 u2 = p / 10.0;
	vec4 c1 = texture(lawn_c, u1);
	vec4 c2 = texture(slab_c, u2);
	float b = smoothstep(-0.10, 0.10, (w - 0.5) * 1.6 + (c2.a - 0.55) * 0.45 - (c1.a - 0.5) * 0.35);   // how much stone

	// (only the grounds that show at this spot are read: 240 fps)
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec4 n = vec4(0.0);
	if (b < 1.0) {
		n = textureGrad(lawn_n, u1, TURN * dx / 7.0, TURN * dy / 7.0);
		n.xy = (transpose(TURN) * (n.xy - 0.5)) + 0.5;
		n *= 1.0 - b;
	}
	if (b > 0.0) {
		n += textureGrad(slab_n, u2, dx / 10.0, dy / 10.0) * b;
	}
	vec3 col = mix(c1.rgb, c2.rgb, b);
	float moss = n.a;
	col *= mix(vec3(1.0), mix(region_stone(reg), region_moss(reg), moss), 0.75);
	col = mix(col, mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.86) * (0.76 - 0.16 * upper), moss);   // (the user: a smidge darker, not so bright green)
	col *= 0.80 + 0.55 * mid.a;           // light and dark patches
	float damp = smoothstep(0.42, 0.66, mid.b + reg.w * 0.12);
	col *= 1.0 - 0.16 * damp;
	ROUGHNESS = mix(mix(0.80, 0.55, damp), 0.95, moss);
	SPECULAR = 0.3;

	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 slope = (n.xy - 0.5) * 2.0 * smoothstep(0.4, 0.9, wn.y);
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
