// A shaft of light on an upright cylinder: soft at the sides, fading out at both ends (2026-12-26)
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.5, 0.16);
varying float up;
void vertex() { up = UV.y * 2.0; }   // 0 at the top, 1 at the foot (a cylinder's side has the upper half of the texture)
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * 1.5 * edge * smoothstep(0.0, 0.75, up) * smoothstep(1.0, 0.9, up);
}
