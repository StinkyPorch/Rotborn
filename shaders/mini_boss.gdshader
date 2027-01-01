// The mini bosses of tools/blender/mini_bosses.py (2026-12-30): colours in the corners, alpha says what it is
// (0 matte, .35 shiny, .7 moss or cloth, 1 glow). UV and UV2.x keep the spot at rest (skin_paint.py minis).
// 2027-01-01: pores, creases and threads instead of smooth plastic, soft light, and a glow with a shape to it.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float glow = 1.5;
uniform vec3 rage = vec3(0.0);
#include "res://shaders/foe_light.gdshaderinc"
#include "res://shaders/foe_grain.gdshaderinc"
void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	float lit = smoothstep(0.85, 0.98, COLOR.a);
	float shiny = smoothstep(0.15, 0.3, COLOR.a) * (1.0 - smoothstep(0.45, 0.6, COLOR.a));
	float soft = smoothstep(0.55, 0.68, COLOR.a) * (1.0 - lit);
	vec3 c = COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float wood = smoothstep(1.15, 1.6, c.r / max(c.g, 0.002)) * smoothstep(1.2, 1.9, c.g / max(c.b, 0.002)) * (1.0 - smoothstep(0.10, 0.25, l)) * (1.0 - shiny);   // brown: bark
	vec3 slope;
	vec4 s = grain(detail, p, vec3(0.62), 0.0, slope);
	float pore = s.a;
	float ridge = s.b;
	float crease = mix(0.70 + 0.55 * pore, mix(0.45, 1.45, ridge) * (0.85 + 0.3 * pore), wood);
	crease = mix(crease, 0.74 + 0.30 * pore + 0.22 * ridge, max(soft, shiny));
	c = mix(vec3(l), c, 0.86) * crease;
	c *= mix(vec3(0.90, 1.0, 1.08), vec3(1.10, 1.0, 0.90), ridge);   // warmer on the ridges, cooler in between
	NORMAL = tilted(NORMAL, VERTEX, p, slope, mix(1.5, 0.6, max(soft, shiny)) * (1.0 + 0.9 * wood) * (1.0 - lit));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = pow(1.0 - ndv, 3.0);
	ALBEDO = c * mix(0.92, 0.35, lit);
	ROUGHNESS = mix(mix(0.82, 0.93, soft), 0.62, shiny);
	SPECULAR = mix(0.45, 0.3, shiny);
	EMISSION = COLOR.rgb * lit * glow * (0.10 + 0.50 * ndv * ndv) * (0.40 + 0.85 * pore) + (bounce(c, l, NORMAL, VIEW, VIEW_MATRIX, c / max(l, 0.02) * 0.45 + 0.2, 0.6) + rage * f) * (1.0 - lit);
}
