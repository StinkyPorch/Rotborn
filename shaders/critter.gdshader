// Skin of the common enemies (enemy_skins.gd LOOKS, 2026-12-28): their painted textures were all the brown of the floor.
// The greys and browns are laid over two colours of the kind's own (deep in the shade, pale where it is lit), what
// was painted in colour stays, wet folds shine, and the edges catch a light of the kind's colour.
shader_type spatial;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D glow : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 tint = vec4(1.0);
uniform vec3 deep : source_color = vec3(0.1);
uniform vec3 pale : source_color = vec3(0.8);
uniform vec3 edge : source_color = vec3(0.6, 0.5, 0.5);
uniform float grade = 0.8;       // how far the browns go to the two colours
uniform vec2 span = vec2(0.02, 0.4);   // darkest and lightest of the painting (linear)
uniform float shine = 2.0;       // the painted glow
uniform vec4 shine_col : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // alpha: how much the glow takes this colour
// a clothed one (meshy_rig.gd ZONES in the corner alpha): trousers and shirt, each deep and pale; skin takes the two above
uniform float zones = 0.0;
uniform vec3 legs_deep : source_color = vec3(0.0);
uniform vec3 legs_pale : source_color = vec3(0.3);
uniform vec3 shirt_deep : source_color = vec3(0.0);
uniform vec3 shirt_pale : source_color = vec3(0.3);
uniform float edge_power = 0.5;
uniform float wet = 0.5;

void fragment() {
	vec3 c = texture(tex, UV).rgb * COLOR.rgb;
	float hi = max(c.r, max(c.g, c.b));
	float sat = (hi - min(c.r, min(c.g, c.b))) / max(hi, 0.004);
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	float k = sqrt(clamp((lum - span.x) / (span.y - span.x), 0.0, 1.0));
	float own = smoothstep(0.72, 0.92, sat) * step(0.02, hi);
	vec3 lo = deep;
	vec3 up_ = pale;
	if (zones > 0.5) {
		float skin = smoothstep(0.6, 0.72, COLOR.a);
		float shirt = smoothstep(0.2, 0.3, COLOR.a);
		lo = mix(mix(legs_deep, shirt_deep, shirt), deep, skin);
		up_ = mix(mix(legs_pale, shirt_pale, shirt), pale, skin);
	}
	c = mix(c, mix(lo, up_, k * k * (3.0 - 2.0 * k)), grade * (1.0 - own)) * tint.rgb;
	vec3 g = texture(glow, UV).rgb;
	g = mix(g, max(g.r, max(g.g, g.b)) * shine_col.rgb, shine_col.a);
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float up = 0.55 + 0.45 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = c;
	NORMAL_MAP = texture(bump, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	EMISSION = g * shine + c * 0.11 + edge * tint.rgb * f * f * f * up * edge_power;
	ROUGHNESS = mix(0.85, 0.36, wet * (1.0 - k * 0.6));
	SPECULAR = 0.45;
}
