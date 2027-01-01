// The Pack Leader and the Bramble King (beast_rig.gd, meshy_rig.gd), 2027-01-01: colour in the corners (sRGB), UV.x glow as
// in hero_grown.gdshader, and the spot a corner had at rest in UV.y and UV2, which gives them fur, bark and bone to look at.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 hero : source_color = vec3(1.0);
uniform float tone = 1.0;
uniform vec3 tile = vec3(0.8);
uniform float along = 0.0;   // 1: the grain runs from head to tail (fur)
#include "res://shaders/foe_light.gdshaderinc"
#include "res://shaders/foe_grain.gdshaderinc"
void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = VIEW;
	}
	vec3 p = vec3(UV.y, UV2);
	vec3 c = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	float g = clamp(UV.x, 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float bone = smoothstep(0.16, 0.40, l);
	vec3 slope;
	vec4 s = grain(detail, p, tile, along, slope);
	vec3 base = c;
	c = mix(vec3(l), c, 0.88);
	c *= mix(mix(0.42, 1.42, s.b), mix(0.78, 1.10, s.b), bone) * (0.80 + 0.36 * s.a);
	c = mix(c, c * vec3(0.74, 0.60, 0.48), bone * smoothstep(0.55, 0.2, s.b));   // stains in old bone
	NORMAL = tilted(NORMAL, VERTEX, p, slope, mix(2.2, 0.8, bone) * (1.0 - g));
	l = dot(c, vec3(0.3, 0.55, 0.15));
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	c *= 0.5 + 0.5 * tone;
	ALBEDO = c * (1.0 - 0.5 * g);
	ROUGHNESS = mix(0.86, 0.55, bone);
	SPECULAR = 0.4;
	float f = 1.0 - ndv;
	EMISSION = base * g * 0.9 * (0.35 + 0.75 * ndv) * (0.6 + 0.6 * s.a) + bounce(c, l, NORMAL, VIEW, VIEW_MATRIX, hero, 0.65) + max(hero - 1.0, vec3(0.0)) * f * f * f * 0.25;
}
