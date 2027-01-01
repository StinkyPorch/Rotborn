// Skin of the common enemies (enemy_skins.gd LOOKS, 2026-12-28). Since 2027-01-01 the pictures themselves hold the kind's
// colours and its material (fur, skin, bark, cloth: tools/blender/skin_paint.py); here is only how light falls on it.
// Soft light that wraps round, a breath of the cave's teal from below instead of black, and no bright line round the edge.
shader_type spatial;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D glow : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 tint = vec4(1.0);
uniform vec3 edge : source_color = vec3(0.6, 0.5, 0.5);
uniform float shine = 2.0;       // the painted glow
uniform vec4 shine_col : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // alpha: how much the glow takes this colour
uniform float edge_power = 0.5;
uniform float wet = 0.5;
uniform float lift = 0.85;

#include "res://shaders/foe_light.gdshaderinc"

void fragment() {
	vec3 c = texture(tex, UV).rgb * COLOR.rgb * tint.rgb * lift;
	vec3 g = texture(glow, UV).rgb;
	g = mix(g, max(g.r, max(g.g, g.b)) * shine_col.rgb, shine_col.a);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	ALBEDO = c;
	NORMAL_MAP = texture(bump, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	EMISSION = g * shine + bounce(c, l, NORMAL, VIEW, VIEW_MATRIX, edge * tint.rgb, edge_power);
	ROUGHNESS = mix(0.88, 0.40, wet * (1.0 - 0.5 * smoothstep(0.1, 0.5, l)));
	SPECULAR = 0.45;
}
