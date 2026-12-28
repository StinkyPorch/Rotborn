// The heroes made by tools/blender/hero_forge.py (2026-12-27): colour, relief and a mask (red glow, green rough,
// blue metal) baked per hero. Lit softly round the shadow side like hero.gdshaderinc, with a thin light in the
// hero's colour along the upper edges. Metal mirrors a made-up cave (dark below, a pale band, the hero's colour above),
// as there is little round them to mirror.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/hero_sway.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 hero : source_color = vec3(1.0);
uniform float glow = 1.0;

varying float metal;

void vertex() {
	VERTEX = swayed(VERTEX, UV2.x, MODEL_MATRIX);
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {   // (a single broken pixel glows like a floodlight)
		NORMAL = VIEW;
	}
	vec3 c = texture(tex, UV).rgb;
	vec3 m = texture(mask, UV).rgb;
	NORMAL_MAP = texture(relief, UV).rgb;
	metal = m.b;
	NORMAL_MAP_DEPTH = mix(1.0, 0.45, metal);   // (the dents of hammered steel looked like melted tin up close)
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c *= 1.0 - 0.34 * smoothstep(0.35, 0.95, l) * (1.0 - metal);   // pale skin, bone and white cloth keep their shapes in strong light
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float high = dot(NORMAL, up) * 0.5 + 0.5;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * (0.25 + 0.75 * high);
	float ry = dot(reflect(-VIEW, NORMAL), up);
	vec3 room = mix(vec3(0.10, 0.11, 0.14), vec3(0.75, 0.82, 0.88), smoothstep(-0.05, 0.35, ry)) * (1.0 - 0.45 * smoothstep(0.45, 0.95, ry)) + hero * 0.18 * smoothstep(0.3, 1.0, ry);
	ALBEDO = c * mix(1.12, 0.8, metal) * (1.0 - m.r * 0.8);
	METALLIC = metal * 0.35;
	ROUGHNESS = m.g;
	SPECULAR = 0.4;
	EMISSION = c * 0.07 + c * m.r * glow + c * room * metal * (1.0 - m.g * 0.7) * 0.55 + mix(hero, vec3(1.0), 0.35) * f * 0.24 * (0.3 + l * 1.2);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float g = mix(160.0, 9.0, ROUGHNESS);
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), g);
	SPECULAR_LIGHT += LIGHT_COLOR * sp * mix(0.35 * (1.0 - ROUGHNESS) * (1.0 - ROUGHNESS), 0.7, metal) * ATTENUATION * SPECULAR_AMOUNT;
}
