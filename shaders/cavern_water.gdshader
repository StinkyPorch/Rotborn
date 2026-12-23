// The waterfall of the Glow Marsh (2026-12-22): streaks running down, brighter foam at the foot
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable, hint_default_white;

void fragment() {
	float fall = TIME * 0.55;
	float a = texture(noises, vec2(UV.x * 0.16, UV.y * 0.022 - fall * 0.24)).a;
	float b = texture(noises, vec2(UV.x * 0.09 + 0.4, UV.y * 0.012 - fall * 0.15)).b;
	float s = smoothstep(0.42, 0.72, a * 0.6 + b * 0.5);
	float side = smoothstep(0.0, 0.22, COLOR.r) * smoothstep(1.0, 0.78, COLOR.r);
	float foot = smoothstep(0.8, 1.0, COLOR.g);
	ALBEDO = mix(vec3(0.05, 0.3, 0.42), vec3(0.7, 0.95, 1.0), s);
	EMISSION = mix(vec3(0.0, 0.10, 0.16), vec3(0.18, 0.55, 0.7), s) * (0.8 + foot);
	ALPHA = clamp((0.28 + 0.6 * s + foot * 0.2) * side, 0.0, 0.92);
	ROUGHNESS = 0.15;
}
