shader_type spatial;
// Modifier glow (2026-12-22): light added on the enemy's own body, strongest at its edges, so a
// fast, frozen or regenerating one shows its colour whatever model it wears. Drawn as the last
// pass of the outline (enemy.gd glow_mat).
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 0.7;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	float pulse = 0.85 + 0.15 * sin(TIME * 3.5);
	ALBEDO = color.rgb * (0.08 + rim * 1.1) * pulse * strength;
	ALPHA = 1.0;
}
