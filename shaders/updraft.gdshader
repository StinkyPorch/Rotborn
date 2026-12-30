// The air over an updraft vent (map_rides.gd _air_mesh), 2026-12-29: a soft column of mist that turns as it rises,
// and three bands of light winding up through it (COLOR.r = 1). Faint while it waits, strong while it blows.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.45, 0.9, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.85);   // (the colour of the vent's lips, low in the column)
uniform float power = 0.0;   // 0 resting .. 1 blowing
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;

varying float band;

void vertex() {
	band = COLOR.r;
	if (band > 0.5) {
		float a = TIME * 1.7;
		VERTEX.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz;
	}
}

void fragment() {
	float up = 1.0 - UV.y;
	vec3 col;
	float a;
	if (band > 0.5) {   // a comet of light: bright head, long tail, thin at both edges
		float run = fract(up * 1.15 - TIME * 0.85 + COLOR.g);
		float across = max(1.0 - abs(UV.x * 2.0 - 1.0) / (0.12 + 0.88 * sin(PI * pow(run, 1.6))), 0.0);   // (pointed at both ends)
		a = across * across * (0.15 + 0.85 * run * run) * smoothstep(0.0, 0.12, run) * smoothstep(1.0, 0.90, run);
		a *= smoothstep(0.03, 0.34, up) * smoothstep(1.0, 0.55, up) * (0.10 + 0.42 * power * power) * (0.2 + 0.8 * abs(dot(normalize(NORMAL), VIEW)));
		col = mix(tint, vec3(1.0), 0.22 * across * run);
	} else {
		float side = abs(dot(normalize(NORMAL), VIEW));
		float turn = up * 0.9 - TIME * 0.12;
		float n = texture(noises, vec2(UV.x * 2.0 + turn, up * 0.55 - TIME * 0.62)).r * 0.6
				+ texture(noises, vec2(UV.x * 3.0 + turn * 1.6 + 0.4, up * 1.1 - TIME * 1.05)).g * 0.4;
		float wisp = smoothstep(0.46, 0.72, n);
		float fade = smoothstep(0.0, 0.34, up) * pow(1.0 - up, 1.5);
		a = (0.07 + 0.34 * wisp) * side * side * fade * power;
		col = mix(mix(tint, warm, 0.55 * smoothstep(0.35, 0.0, up)), vec3(1.0), 0.12 * wisp);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
