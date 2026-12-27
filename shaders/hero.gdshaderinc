// The seven heroes (hero_growth.gd), 2026-12-24: their own textures, a little richer, lit softly round the
// shadow side, with light in the hero's colour along the upper edges so they read against the dark cave.
// GROWTH (hero_grown.gdshader): the mushrooms on them (models/heroes/growth): colour in the vertices (sRGB), UV.x glow.

uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D em_tex : source_color, hint_default_black, repeat_enable;
uniform vec4 base : source_color = vec4(1.0);
uniform float relief_amt = 0.0;
uniform float metal = 0.0;
uniform float rough = 0.86;
uniform float em = 0.0;
uniform vec3 hero : source_color = vec3(1.0);
uniform float tone = 1.0;   // below 1: a calmer colour

void fragment() {
	// (a single broken pixel glows like a floodlight: nothing below zero into pow, no normal without a length)
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = VIEW;
	}
	vec3 c;
	vec3 e;
#ifdef GROWTH
		c = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
		e = c * clamp(UV.x, 0.0, 1.0) * 0.9;
#else
		c = texture(tex, UV).rgb * clamp(COLOR.rgb, 0.0, 1.0) * base.rgb;
		e = texture(em_tex, UV).rgb * em;
		if (relief_amt > 0.0) {
			NORMAL_MAP = texture(relief, UV).rgb;
			NORMAL_MAP_DEPTH = relief_amt;
		}
#endif
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = max(mix(vec3(l), c, 1.1), vec3(0.0));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	f *= 0.35 + 0.65 * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0);
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.4 + 0.6 * tone) * tone;
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	EMISSION = e + mix(hero, vec3(1.0), 0.25) * f * 0.45 * (0.35 + l * 1.5);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.7 + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), mix(120.0, 10.0, ROUGHNESS));
	SPECULAR_LIGHT += LIGHT_COLOR * sp * mix(0.5 * (1.0 - ROUGHNESS) * (1.0 - ROUGHNESS), 0.8, METALLIC) * ATTENUATION * SPECULAR_AMOUNT;
}
