// Soft cloud / mist bank (weather.gd, 2026-12-18). A noise texture drifting through a round
// soft-edged card. Lit only by its own color (the weather sets it for day and night).
// billboard = 1: turns to face the camera (ground mist); 0: stays flat (clouds under the ceiling).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.6, 0.58, 0.55);
uniform float opacity = 0.0;
uniform vec2 drift = vec2(0.01, 0.004);
uniform float seed = 0.0;
uniform float billboard = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	if (billboard > 0.5) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec2 uv = UV * 0.8 + vec2(seed, seed * 1.7) + TIME * drift;
	float n = texture(noise_tex, uv).r * 0.65 + texture(noise_tex, uv * 2.3 - TIME * drift * 1.6).r * 0.35;
	float r = length(UV - 0.5) * 2.0;
	float a = smoothstep(1.0, 0.35, r) * smoothstep(0.35, 0.75, n);
	ALBEDO = tint * (0.8 + 0.4 * n);
	// soft where the card meets the floor or a wall (it used to end in a hard line), and up close
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = -behind.z / behind.w + VERTEX.z;
	a *= smoothstep(0.0, 2.5, gap) * smoothstep(1.0, 6.0, -VERTEX.z);
	ALPHA = a * opacity;
}
