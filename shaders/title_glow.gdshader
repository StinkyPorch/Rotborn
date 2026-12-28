// Light along the edges of the title's mushrooms, laid over their own look (title_stage.gd)
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float at = 0.0;
uniform float pulse = 0.0;
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	float beat = 0.85 + 0.25 * sin(TIME * 1.6 + at * 2.0);
	ALBEDO = col * col * (0.10 + 1.1 * edge) * (beat + pulse * 2.0);
}
